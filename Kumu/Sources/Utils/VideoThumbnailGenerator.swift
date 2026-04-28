import AVFoundation
import CoreGraphics
import CoreServices
import Foundation
import QuickLookThumbnailing

enum VideoThumbnailGeneratorError: Error {
  case unableToGenerateImage
  case unableToEncodeImage
}

enum VideoThumbnailGenerator {
  struct Result: Sendable {
    let data: Data?
    let duration: TimeInterval?
  }

  private static var thumbnailMaximumSize: CGSize {
    ThumbnailDataFactory.videoCoverMaximumSize
  }

  private static let videoFileTypeExtensions: [String: Set<String>] = [
    "com.apple.quicktime-movie": ["mov", "qt"],
    "public.mpeg-4": ["mp4"],
    "com.apple.m4v-video": ["m4v"],
    "public.mpeg": ["mpeg", "mpg", "mpe", "m1v", "mpv"],
    "public.mpeg-2-video": ["m2v", "mpv2"],
    "public.mpeg-2-transport-stream": ["ts", "mts", "m2t", "m2ts"],
    "public.avi": ["avi"],
    "public.dv-movie": ["dv", "dif"],
    "public.3gpp": ["3gp", "3gpp", "sdv"],
    "public.3gpp2": ["3g2", "3gp2"],
    "public.m3u-playlist": ["m3u", "m3u8"],
    "com.apple.immersive-video": ["aivu"],
  ]

  private static let quickLookFallbackVideoFileExtensions: Set<String> = [
    "webm",
    "mkv",
    "flv",
    "ogv",
  ]

  private static let supportedVideoFileTypeIdentifiers = Set(
    AVURLAsset.audiovisualTypes().map(\.rawValue)
  )
  .intersection(videoFileTypeExtensions.keys)

  private static let supportedVideoFileExtensions: Set<String> = {
    videoFileTypeExtensions.reduce(into: Set<String>()) { extensions, fileType in
      guard supportedVideoFileTypeIdentifiers.contains(fileType.key) else {
        return
      }
      extensions.formUnion(fileType.value)
    }
  }()

  static func canGenerateThumbnail(for url: URL) -> Bool {
    if let contentType = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType,
      supportedVideoFileTypeIdentifiers.contains(contentType.identifier)
    {
      return true
    }

    let ext = FileUtils.fileExtension(of: url)
    return supportedVideoFileExtensions.contains(ext)
      || quickLookFallbackVideoFileExtensions.contains(ext)
  }

  static func makeThumbnail(for url: URL) async -> Result {
    let asset = AVURLAsset(url: url)
    let duration = await videoDuration(for: url, asset: asset)

    if let artworkData = await makeEmbeddedArtworkThumbnailData(for: asset) {
      return Result(data: artworkData, duration: duration)
    }

    if let quickLookData = try? await makeQuickLookThumbnailData(for: url) {
      return Result(data: quickLookData, duration: duration)
    }

    if let ffmpegData = FFmpegToolRunner.makeFrameThumbnailData(
      for: url,
      maximumSize: thumbnailMaximumSize
    ) {
      return Result(
        data: ThumbnailDataFactory.videoCoverData(from: ffmpegData) ?? ffmpegData,
        duration: duration
      )
    }

    if let firstFrameData = try? await makeFirstFrameThumbnailData(for: asset) {
      return Result(data: firstFrameData, duration: duration)
    }

    return Result(data: nil, duration: duration)
  }

  static func makeThumbnailData(for url: URL) async throws -> Data {
    guard let data = await makeThumbnail(for: url).data else {
      throw VideoThumbnailGeneratorError.unableToGenerateImage
    }

    return data
  }

  private static func videoDuration(for url: URL, asset: AVURLAsset) async -> TimeInterval? {
    if let duration = try? await asset.load(.duration) {
      let seconds = duration.seconds
      if seconds.isFinite, seconds > 0 {
        return seconds
      }
    }

    if let duration = FFmpegToolRunner.videoDuration(for: url) {
      return duration
    }

    return metadataDuration(for: url)
  }

  private static func metadataDuration(for url: URL) -> TimeInterval? {
    guard
      let item = MDItemCreateWithURL(nil, url as CFURL),
      let value = MDItemCopyAttribute(item, kMDItemDurationSeconds)
    else {
      return nil
    }

    if let number = value as? NSNumber {
      let seconds = number.doubleValue
      return seconds.isFinite && seconds > 0 ? seconds : nil
    }

    return nil
  }

  private static func makeEmbeddedArtworkThumbnailData(for asset: AVURLAsset) async -> Data? {
    let commonMetadata = (try? await asset.load(.commonMetadata)) ?? []
    let metadata = (try? await asset.load(.metadata)) ?? []

    for item in commonMetadata + metadata
    where item.commonKey == .commonKeyArtwork
      || item.identifier == .commonIdentifierArtwork
    {
      if let data = try? await item.load(.dataValue),
        let thumbnailData = ThumbnailDataFactory.videoCoverData(from: data)
      {
        return thumbnailData
      }
    }

    return nil
  }

  private static func makeQuickLookThumbnailData(for url: URL) async throws -> Data {
    try await withCheckedThrowingContinuation { continuation in
      let request = QLThumbnailGenerator.Request(
        fileAt: url,
        size: thumbnailMaximumSize,
        scale: 1,
        representationTypes: .thumbnail
      )

      QLThumbnailGenerator.shared.generateBestRepresentation(for: request) {
        representation, error in
        if let error {
          continuation.resume(throwing: error)
          return
        }

        guard
          let image = representation?.cgImage,
          let thumbnailData = ThumbnailDataFactory.videoCoverData(from: image)
        else {
          continuation.resume(throwing: VideoThumbnailGeneratorError.unableToGenerateImage)
          return
        }

        continuation.resume(returning: thumbnailData)
      }
    }
  }

  private static func makeFirstFrameThumbnailData(for asset: AVURLAsset) async throws -> Data {
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = thumbnailMaximumSize

    let image = try await makeCGImage(with: generator, times: await frameCandidateTimes(for: asset))
    guard let thumbnailData = ThumbnailDataFactory.videoCoverData(from: image) else {
      throw VideoThumbnailGeneratorError.unableToEncodeImage
    }

    return thumbnailData
  }

  private static func frameCandidateTimes(for asset: AVURLAsset) async -> [CMTime] {
    var times: [CMTime] = [.zero, CMTime(seconds: 0.1, preferredTimescale: 600)]

    if let duration = try? await asset.load(.duration) {
      let durationSeconds = duration.seconds
      if durationSeconds.isFinite, durationSeconds > 1 {
        times.append(CMTime(seconds: min(1, durationSeconds), preferredTimescale: 600))
        times.append(CMTime(seconds: durationSeconds * 0.05, preferredTimescale: 600))
      }
    }

    return times
  }

  private static func makeCGImage(
    with generator: AVAssetImageGenerator,
    times: [CMTime]
  ) async throws -> CGImage {
    var lastError: Error?

    for time in times {
      do {
        return try await makeCGImage(with: generator, time: time)
      } catch {
        lastError = error
      }
    }

    throw lastError ?? VideoThumbnailGeneratorError.unableToGenerateImage
  }

  private static func makeCGImage(with generator: AVAssetImageGenerator, time: CMTime) async throws
    -> CGImage
  {
    try await withCheckedThrowingContinuation { continuation in
      generator.generateCGImageAsynchronously(for: time) { image, _, error in
        if let error {
          continuation.resume(throwing: error)
          return
        }

        guard let image else {
          continuation.resume(throwing: VideoThumbnailGeneratorError.unableToGenerateImage)
          return
        }

        continuation.resume(returning: image)
      }
    }
  }

}
