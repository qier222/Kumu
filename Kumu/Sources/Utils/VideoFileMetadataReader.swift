import AVFoundation
import CoreMedia
import CoreServices
import Foundation

enum VideoFileMetadataReader {
  static func load(
    for url: URL,
    asset: AVURLAsset? = nil
  ) async -> VideoFileMetadata {
    let asset = asset ?? AVURLAsset(url: url)
    let tracks = (try? await asset.loadTracks(withMediaType: .video)) ?? []
    let track = tracks.first

    let duration = await readDuration(for: url, asset: asset)
    let format = videoFormat(for: url)
    let dimensions = await videoDimensions(track: track)
    let frameRate = await videoFrameRate(track: track)
    let codec = await videoCodec(track: track)
    let isPlayable = (try? await asset.load(.isPlayable)) ?? false
    let ffmpegMetadata =
      duration == nil || dimensions == nil || frameRate == nil || codec == nil
      ? FFmpegToolRunner.videoMetadata(for: url)
      : nil

    return VideoFileMetadata(
      format: format,
      duration: duration ?? ffmpegMetadata?.duration,
      dimensions: dimensions ?? ffmpegMetadata?.dimensions,
      frameRate: frameRate ?? ffmpegMetadata?.frameRate,
      codec: codec ?? ffmpegMetadata?.codec,
      isPlayable: isPlayable
    )
  }

  private static func readDuration(for url: URL, asset: AVURLAsset) async -> TimeInterval? {
    if let duration = try? await asset.load(.duration),
      let seconds = normalizedDuration(duration.seconds)
    {
      return seconds
    }

    return metadataDuration(for: url)
  }

  private static func normalizedDuration(_ duration: TimeInterval?) -> TimeInterval? {
    guard let duration, duration.isFinite, duration > 0 else {
      return nil
    }

    return duration
  }

  private static func metadataDuration(for url: URL) -> TimeInterval? {
    guard
      let item = MDItemCreateWithURL(nil, url as CFURL),
      let value = MDItemCopyAttribute(item, kMDItemDurationSeconds)
    else {
      return nil
    }

    if let number = value as? NSNumber {
      return normalizedDuration(number.doubleValue)
    }

    return nil
  }

  private static func videoFormat(for url: URL) -> String? {
    let fileExtension = FileUtils.fileExtension(of: url).uppercased()
    if !fileExtension.isEmpty {
      return fileExtension
    }

    let values = try? url.resourceValues(forKeys: [.contentTypeKey])
    return values?.contentType?.preferredFilenameExtension?.uppercased()
  }

  private static func videoDimensions(track: AVAssetTrack?) async -> String? {
    guard let track else { return nil }

    let naturalSize = (try? await track.load(.naturalSize)) ?? .zero
    let preferredTransform = (try? await track.load(.preferredTransform)) ?? .identity
    let transformedSize = naturalSize.applying(preferredTransform)
    let width = Int(abs(transformedSize.width).rounded())
    let height = Int(abs(transformedSize.height).rounded())

    guard width > 0, height > 0 else {
      return nil
    }

    return "\(width)x\(height)"
  }

  private static func videoFrameRate(track: AVAssetTrack?) async -> String? {
    guard let track,
      let frameRate = try? await track.load(.nominalFrameRate),
      frameRate.isFinite,
      frameRate > 0
    else {
      return nil
    }

    if frameRate.rounded() == frameRate {
      return "\(Int(frameRate)) fps"
    }

    return String(format: "%.2f fps", Double(frameRate))
  }

  private static func videoCodec(track: AVAssetTrack?) async -> String? {
    guard let track,
      let formatDescriptions = try? await track.load(.formatDescriptions),
      let formatDescription = formatDescriptions.first
    else {
      return nil
    }

    return codecName(for: CMFormatDescriptionGetMediaSubType(formatDescription))
  }

  private static func codecName(for mediaSubType: FourCharCode) -> String? {
    switch mediaSubType {
    case kCMVideoCodecType_H264:
      return "H.264"
    case kCMVideoCodecType_HEVC:
      return "HEVC"
    case kCMVideoCodecType_MPEG4Video:
      return "MPEG-4"
    case kCMVideoCodecType_JPEG:
      return "Motion JPEG"
    case kCMVideoCodecType_AppleProRes422:
      return "ProRes 422"
    case kCMVideoCodecType_AppleProRes4444:
      return "ProRes 4444"
    default:
      let code = fourCharacterCode(mediaSubType)
      return code.isEmpty ? nil : code
    }
  }

  private static func fourCharacterCode(_ code: FourCharCode) -> String {
    let bytes: [UInt8] = [
      UInt8((code >> 24) & 0xff),
      UInt8((code >> 16) & 0xff),
      UInt8((code >> 8) & 0xff),
      UInt8(code & 0xff),
    ]

    return String(bytes: bytes, encoding: .macOSRoman)?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
  }
}
