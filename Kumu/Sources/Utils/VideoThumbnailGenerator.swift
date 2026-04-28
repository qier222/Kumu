import AVFoundation
import CoreGraphics
import CoreServices
import Foundation
import ImageIO
import QuickLookThumbnailing
import UniformTypeIdentifiers

enum VideoThumbnailGeneratorError: Error {
  case unableToGenerateImage
  case unableToEncodeImage
}

enum VideoThumbnailGenerator {
  struct Result: Sendable {
    let data: Data?
    let duration: TimeInterval?
  }

  private static let thumbnailMaximumSize = CGSize(width: 360, height: 220)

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
      return Result(data: ffmpegData, duration: duration)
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
        let pngData = pngDataFittingThumbnailSize(from: data)
      {
        return pngData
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
          let pngData = pngDataFittingThumbnailSize(from: image)
        else {
          continuation.resume(throwing: VideoThumbnailGeneratorError.unableToGenerateImage)
          return
        }

        continuation.resume(returning: pngData)
      }
    }
  }

  private static func makeFirstFrameThumbnailData(for asset: AVURLAsset) async throws -> Data {
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = thumbnailMaximumSize

    let image = try await makeCGImage(with: generator, times: await frameCandidateTimes(for: asset))
    guard let pngData = pngDataFittingThumbnailSize(from: image) else {
      throw VideoThumbnailGeneratorError.unableToEncodeImage
    }

    return pngData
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

  private static func pngDataFittingThumbnailSize(from data: Data) -> Data? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
      return nil
    }

    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: Int(
        max(thumbnailMaximumSize.width, thumbnailMaximumSize.height)
      ),
    ]

    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
      return nil
    }

    return pngDataFittingThumbnailSize(from: image)
  }

  private static func pngDataFittingThumbnailSize(from image: CGImage) -> Data? {
    guard let fittedImage = imageFittingThumbnailSize(image) else {
      return nil
    }

    return pngData(from: fittedImage)
  }

  private static func imageFittingThumbnailSize(_ image: CGImage) -> CGImage? {
    let width = CGFloat(image.width)
    let height = CGFloat(image.height)
    guard width > 0, height > 0 else {
      return nil
    }

    let scale = min(thumbnailMaximumSize.width / width, thumbnailMaximumSize.height / height, 1)
    guard scale < 1 else {
      return image
    }

    let targetWidth = max(Int((width * scale).rounded()), 1)
    let targetHeight = max(Int((height * scale).rounded()), 1)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

    guard
      let context = CGContext(
        data: nil,
        width: targetWidth,
        height: targetHeight,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
      )
    else {
      return nil
    }

    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
    return context.makeImage()
  }

  private static func pngData(from image: CGImage) -> Data? {
    let data = NSMutableData()
    guard
      let destination = CGImageDestinationCreateWithData(
        data,
        UTType.png.identifier as CFString,
        1,
        nil
      )
    else {
      return nil
    }

    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
      return nil
    }

    return data as Data
  }
}
