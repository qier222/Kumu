import CoreGraphics
import Foundation

enum FFmpegToolRunner {
  private static let toolsSubdirectory = "FFmpeg"
  private static let ffmpegName = "ffmpeg"

  static func videoDuration(for url: URL) -> TimeInterval? {
    guard let ffmpegURL = toolURL(named: ffmpegName) else {
      return nil
    }

    let probeOutput = run(
      executableURL: ffmpegURL,
      arguments: [
        "-hide_banner",
        "-nostdin",
        "-i",
        url.path,
      ]
    )

    if let duration = duration(fromFFmpegOutput: probeOutput.standardError) {
      return duration
    }

    let scanOutput = run(
      executableURL: ffmpegURL,
      arguments: [
        "-hide_banner",
        "-nostdin",
        "-loglevel", "info",
        "-progress", "pipe:1",
        "-i", url.path,
        "-map", "0:v:0",
        "-c", "copy",
        "-f", "null",
        "/dev/null",
      ]
    )

    return duration(fromFFmpegProgressOutput: scanOutput.standardOutput)
  }

  static func makeFrameThumbnailData(for url: URL, maximumSize: CGSize) -> Data? {
    guard let ffmpegURL = toolURL(named: ffmpegName) else {
      return nil
    }

    if let attachmentData = makeAttachmentThumbnailData(for: url, executableURL: ffmpegURL) {
      return attachmentData
    }

    let decoderNames = preferredVideoDecoders(
      for: url,
      executableURL: ffmpegURL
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

  static func duration(fromFFmpegProgressOutput output: Data) -> TimeInterval? {
    guard
      let outputText = String(data: output, encoding: .utf8),
      let duration = duration(fromFFmpegProgressOutput: outputText),
      duration.isFinite,
      duration > 0
    else {
      return nil
    }

    return duration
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

  private static func duration(fromFFmpegProgressOutput output: String) -> TimeInterval? {
    let pattern = #"(?:time|out_time)=\s*(\d+):(\d+):(\d+(?:\.\d+)?)"#
    guard
      let regex = try? NSRegularExpression(pattern: pattern),
      let match = regex.matches(
        in: output,
        range: NSRange(output.startIndex..., in: output)
      ).last,
      let matchRange = Range(match.range, in: output)
    else {
      return nil
    }

    let durationText = String(output[matchRange])
      .replacingOccurrences(of: "out_time=", with: "")
      .replacingOccurrences(of: "time=", with: "")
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
      currentDirectoryURL: attachmentDirectory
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
    executableURL: URL
  ) -> [String?] {
    guard videoCodecName(for: url, executableURL: executableURL) == "av1" else {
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
      ]
    )

    guard let outputText = String(data: output.standardError, encoding: .utf8) else {
      return nil
    }

    let pattern = #"Video:\s*([^,\s]+)"#
    guard
      let regex = try? NSRegularExpression(pattern: pattern),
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
        ]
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

  private static func run(
    executableURL: URL,
    arguments: [String],
    currentDirectoryURL: URL? = nil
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

    guard
      let standardOutput = try? FileHandle(forWritingTo: standardOutputURL),
      let standardError = try? FileHandle(forWritingTo: standardErrorURL)
    else {
      return ProcessOutput(exitStatus: -1, standardOutput: Data(), standardError: Data())
    }

    process.executableURL = executableURL
    process.arguments = arguments
    process.currentDirectoryURL = currentDirectoryURL
    process.standardOutput = standardOutput
    process.standardError = standardError

    do {
      try process.run()
      process.waitUntilExit()
    } catch {
      try? standardOutput.close()
      try? standardError.close()
      return ProcessOutput(exitStatus: -1, standardOutput: Data(), standardError: Data())
    }

    try? standardOutput.close()
    try? standardError.close()

    return ProcessOutput(
      exitStatus: process.terminationStatus,
      standardOutput: (try? Data(contentsOf: standardOutputURL)) ?? Data(),
      standardError: (try? Data(contentsOf: standardErrorURL)) ?? Data()
    )
  }
}

private struct ProcessOutput {
  let exitStatus: Int32
  let standardOutput: Data
  let standardError: Data
}
