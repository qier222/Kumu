import CoreGraphics
import Foundation

enum FFmpegToolRunner {
  private static let toolsSubdirectory = "FFmpeg"
  private static let ffmpegName = "ffmpeg"
  private static let metadataTimeout: TimeInterval = 10
  private static let thumbnailTimeout: TimeInterval = 15

  private static let dimensionsRegex = try? NSRegularExpression(pattern: #"\b(\d{2,5})x(\d{2,5})\b"#)
  private static let frameRateRegex = try? NSRegularExpression(pattern: #"(\d+(?:\.\d+)?)\s*fps"#)
  private static let codecRegex = try? NSRegularExpression(pattern: #"Video:\s*([^,\s(]+)"#)
  private static let rawCodecRegex = try? NSRegularExpression(pattern: #"Video:\s*([^,\s]+)"#)

  static func videoMetadata(for url: URL) -> VideoFileMetadata? {
    guard let ffmpegURL = toolURL(named: ffmpegName) else {
      return nil
    }

    let output = run(
      executableURL: ffmpegURL,
      arguments: [
        "-hide_banner",
        "-nostdin",
        "-i",
        url.path,
      ],
      timeout: metadataTimeout
    )

    return metadata(fromFFmpegOutput: output.standardError)
  }

  static func makeFrameThumbnailData(
    for url: URL,
    maximumSize: CGSize,
    knownCodec: String? = nil
  ) -> Data? {
    guard let ffmpegURL = toolURL(named: ffmpegName) else {
      return nil
    }

    if let attachmentData = makeAttachmentThumbnailData(for: url, executableURL: ffmpegURL) {
      return attachmentData
    }

    let decoderNames = preferredVideoDecoders(
      for: url,
      executableURL: ffmpegURL,
      knownCodec: knownCodec
    )
    for decoderName in decoderNames {
      for seekTime in ["1", "0.1", "0"] {
        if let data = makeFrameThumbnailData(
          for: url,
          executableURL: ffmpegURL,
          decoderName: decoderName,
          seekTime: seekTime,
          maximumSize: maximumSize
        ) {
          return data
        }
      }
    }

    return nil
  }

  static func duration(fromFFmpegOutput output: Data) -> TimeInterval? {
    guard
      let outputText = String(data: output, encoding: .utf8),
      let duration = duration(fromFFmpegOutput: outputText),
      duration.isFinite,
      duration > 0
    else {
      return nil
    }

    return duration
  }

  static func metadata(fromFFmpegOutput output: Data) -> VideoFileMetadata? {
    guard let outputText = String(data: output, encoding: .utf8) else {
      return nil
    }

    let streamMetadata = streamMetadata(fromFFmpegOutput: outputText)
    let duration = duration(fromFFmpegOutput: output)
    guard duration != nil || streamMetadata != nil else {
      return nil
    }

    return VideoFileMetadata(
      duration: duration,
      dimensions: streamMetadata?.dimensions,
      frameRate: streamMetadata?.frameRate,
      codec: streamMetadata?.codec
    )
  }

  private static func duration(fromFFmpegOutput output: String) -> TimeInterval? {
    guard
      let durationRange = output.range(
        of: #"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)"#,
        options: .regularExpression
      )
    else {
      return nil
    }

    let durationText = String(output[durationRange])
      .replacingOccurrences(of: "Duration:", with: "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return duration(fromTimecodeText: durationText)
  }

  private static func duration(fromTimecodeText durationText: String) -> TimeInterval? {
    let parts = durationText.split(separator: ":")
    guard
      parts.count == 3,
      let hours = TimeInterval(parts[0]),
      let minutes = TimeInterval(parts[1]),
      let seconds = TimeInterval(parts[2])
    else {
      return nil
    }

    return hours * 3600 + minutes * 60 + seconds
  }

  private static func streamMetadata(
    fromFFmpegOutput output: String
  ) -> (dimensions: String?, frameRate: String?, codec: String?)? {
    guard
      let line = output.components(separatedBy: .newlines)
        .first(where: { $0.contains(" Video: ") || $0.contains(" Video:") })
    else {
      return nil
    }

    let dimensions = firstMatch(
      in: line,
      regex: dimensionsRegex,
      transform: { "\($0[1])x\($0[2])" }
    )
    let frameRate = firstMatch(
      in: line,
      regex: frameRateRegex,
      transform: { formattedFrameRate($0[1]) }
    )
    let codec = firstMatch(
      in: line,
      regex: codecRegex,
      transform: { displayCodecName($0[1]) }
    )

    guard dimensions != nil || frameRate != nil || codec != nil else {
      return nil
    }

    return (dimensions, frameRate, codec)
  }

  private static func firstMatch(
    in text: String,
    regex: NSRegularExpression?,
    transform: ([String]) -> String?
  ) -> String? {
    guard
      let regex,
      let match = regex.firstMatch(
        in: text,
        range: NSRange(text.startIndex..., in: text)
      )
    else {
      return nil
    }

    let values = (0..<match.numberOfRanges).map { index -> String in
      guard let range = Range(match.range(at: index), in: text) else {
        return ""
      }

      return String(text[range])
    }

    return transform(values)
  }

  private static func formattedFrameRate(_ text: String) -> String? {
    guard let value = Double(text), value.isFinite, value > 0 else {
      return nil
    }

    if value.rounded() == value {
      return "\(Int(value)) fps"
    }

    return String(format: "%.2f fps", value)
  }

  private static func displayCodecName(_ codec: String) -> String? {
    switch codec.lowercased() {
    case "h264":
      return "H.264"
    case "hevc", "h265":
      return "HEVC"
    case "mpeg4":
      return "MPEG-4"
    case "mjpeg":
      return "Motion JPEG"
    case "prores":
      return "ProRes"
    case "av1":
      return "AV1"
    case "vp8":
      return "VP8"
    case "vp9":
      return "VP9"
    default:
      return codec.isEmpty ? nil : codec
    }
  }

  private static func makeAttachmentThumbnailData(for url: URL, executableURL: URL) -> Data? {
    let supportedContainers = ["mkv", "webm"]
    guard supportedContainers.contains(url.pathExtension.lowercased()) else {
      return nil
    }

    let attachmentDirectory = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    do {
      try FileManager.default.createDirectory(
        at: attachmentDirectory,
        withIntermediateDirectories: true
      )
    } catch {
      return nil
    }
    defer {
      try? FileManager.default.removeItem(at: attachmentDirectory)
    }

    _ = run(
      executableURL: executableURL,
      arguments: [
        "-hide_banner",
        "-nostdin",
        "-loglevel", "error",
        "-y",
        "-dump_attachment:t", "",
        "-i", url.path,
      ],
      currentDirectoryURL: attachmentDirectory,
      timeout: metadataTimeout
    )

    guard
      let enumerator = FileManager.default.enumerator(
        at: attachmentDirectory,
        includingPropertiesForKeys: [.isRegularFileKey]
      )
    else {
      return nil
    }

    for case let fileURL as URL in enumerator {
      guard
        (try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
        let data = try? Data(contentsOf: fileURL),
        isSupportedArtworkData(data)
      else {
        continue
      }

      return data
    }

    return nil
  }

  private static func isSupportedArtworkData(_ data: Data) -> Bool {
    let bytes = [UInt8](data.prefix(12))
    let pngSignature: [UInt8] = [0x89, 0x50, 0x4e, 0x47]
    let jpegSignature: [UInt8] = [0xff, 0xd8, 0xff]
    let webpRIFFSignature = Array("RIFF".utf8)
    let webpWEBPSignature = Array("WEBP".utf8)

    return bytes.starts(with: pngSignature)
      || bytes.starts(with: jpegSignature)
      || (
        bytes.count >= 12
          && bytes[0..<4].elementsEqual(webpRIFFSignature)
          && bytes[8..<12].elementsEqual(webpWEBPSignature)
      )
  }

  private static func preferredVideoDecoders(
    for url: URL,
    executableURL: URL,
    knownCodec: String?
  ) -> [String?] {
    let resolvedCodec =
      knownCodec?.lowercased()
      ?? videoCodecName(for: url, executableURL: executableURL)
    guard resolvedCodec == "av1" else {
      return [nil]
    }

    return ["libdav1d", nil]
  }

  private static func videoCodecName(for url: URL, executableURL: URL) -> String? {
    let output = run(
      executableURL: executableURL,
      arguments: [
        "-hide_banner",
        "-nostdin",
        "-i",
        url.path,
      ],
      timeout: metadataTimeout
    )

    guard let outputText = String(data: output.standardError, encoding: .utf8) else {
      return nil
    }

    guard
      let regex = rawCodecRegex,
      let match = regex.firstMatch(
        in: outputText,
        range: NSRange(outputText.startIndex..., in: outputText)
      ),
      match.numberOfRanges > 1,
      let codecRange = Range(match.range(at: 1), in: outputText)
    else {
      return nil
    }

    return String(outputText[codecRange]).lowercased()
  }

  private static func makeFrameThumbnailData(
    for url: URL,
    executableURL: URL,
    decoderName: String?,
    seekTime: String,
    maximumSize: CGSize
  ) -> Data? {
    let outputURL = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString)
      .appendingPathExtension("png")
    defer {
      try? FileManager.default.removeItem(at: outputURL)
    }

    let width = max(Int(maximumSize.width.rounded()), 1)
    let height = max(Int(maximumSize.height.rounded()), 1)
    let scaleFilter = "scale=\(width):\(height):force_original_aspect_ratio=decrease"
    let output = run(
      executableURL: executableURL,
      arguments: [
        "-hide_banner",
        "-nostdin",
        "-loglevel", "error",
        "-xerror",
        "-y",
        "-ss", seekTime,
      ]
        + decoderArguments(for: decoderName)
        + [
          "-i", url.path,
          "-map", "0:v:0",
          "-an",
          "-sn",
          "-dn",
          "-frames:v", "1",
          "-vf", scaleFilter,
          "-update", "1",
          "-f", "image2",
          outputURL.path,
        ],
      timeout: thumbnailTimeout
    )

    guard output.exitStatus == 0 else {
      return nil
    }

    return try? Data(contentsOf: outputURL)
  }

  private static func decoderArguments(for decoderName: String?) -> [String] {
    guard let decoderName else {
      return []
    }

    return ["-c:v", decoderName]
  }

  private static func toolURL(named name: String) -> URL? {
    Bundle.main.url(forResource: name, withExtension: nil, subdirectory: toolsSubdirectory)
      ?? Bundle.main.url(forResource: name, withExtension: nil)
  }

  static func run(
    executableURL: URL,
    arguments: [String],
    currentDirectoryURL: URL? = nil,
    timeout: TimeInterval = 15
  ) -> ProcessOutput {
    let process = Process()
    let standardOutputURL = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString)
    let standardErrorURL = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString)
    _ = FileManager.default.createFile(atPath: standardOutputURL.path, contents: nil)
    _ = FileManager.default.createFile(atPath: standardErrorURL.path, contents: nil)
    defer {
      try? FileManager.default.removeItem(at: standardOutputURL)
      try? FileManager.default.removeItem(at: standardErrorURL)
    }

    let standardOutput = try? FileHandle(forWritingTo: standardOutputURL)
    let standardError = try? FileHandle(forWritingTo: standardErrorURL)
    defer {
      try? standardOutput?.close()
      try? standardError?.close()
    }

    guard let standardOutput, let standardError else {
      return ProcessOutput(exitStatus: -1, standardOutput: Data(), standardError: Data(), timedOut: false)
    }

    process.executableURL = executableURL
    process.arguments = arguments
    process.currentDirectoryURL = currentDirectoryURL
    process.standardOutput = standardOutput
    process.standardError = standardError

    let exitSemaphore = DispatchSemaphore(value: 0)
    process.terminationHandler = { _ in
      exitSemaphore.signal()
    }

    do {
      try process.run()
    } catch {
      return ProcessOutput(exitStatus: -1, standardOutput: Data(), standardError: Data(), timedOut: false)
    }

    let waitResult = exitSemaphore.wait(timeout: .now() + max(timeout, 0.1))
    if waitResult == .timedOut {
      if process.isRunning {
        process.terminate()
        if exitSemaphore.wait(timeout: .now() + 1) == .timedOut, process.isRunning {
          kill(process.processIdentifier, SIGKILL)
          _ = exitSemaphore.wait(timeout: .now() + 1)
        }
      }
      return ProcessOutput(exitStatus: -1, standardOutput: Data(), standardError: Data(), timedOut: true)
    }

    return ProcessOutput(
      exitStatus: process.terminationStatus,
      standardOutput: (try? Data(contentsOf: standardOutputURL)) ?? Data(),
      standardError: (try? Data(contentsOf: standardErrorURL)) ?? Data(),
      timedOut: false
    )
  }
}

struct ProcessOutput {
  let exitStatus: Int32
  let standardOutput: Data
  let standardError: Data
  let timedOut: Bool
}
