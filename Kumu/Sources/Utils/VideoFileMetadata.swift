import Foundation

struct VideoFileMetadata: Equatable, Sendable {
  private static let separator = "\t"
  private static let fieldCount = 6

  let format: String?
  let duration: TimeInterval?
  let dimensions: String?
  let frameRate: String?
  let codec: String?
  let isPlayable: Bool

  init(
    format: String? = nil,
    duration: TimeInterval? = nil,
    dimensions: String? = nil,
    frameRate: String? = nil,
    codec: String? = nil,
    isPlayable: Bool = false
  ) {
    self.format = Self.nonEmpty(format)
    self.duration = Self.normalized(duration)
    self.dimensions = Self.nonEmpty(dimensions)
    self.frameRate = Self.nonEmpty(frameRate)
    self.codec = Self.nonEmpty(codec)
    self.isPlayable = isPlayable
  }

  init?(encoded: String?) {
    guard let encoded else {
      return nil
    }

    let fields = encoded.components(separatedBy: Self.separator)
    guard fields.count == Self.fieldCount else {
      return nil
    }

    self.init(
      format: fields[1],
      duration: TimeInterval(fields[0]),
      dimensions: fields[2],
      frameRate: fields[3],
      codec: fields[4],
      isPlayable: fields[5] == "1"
    )
  }

  var encoded: String {
    [
      duration.map { String($0) } ?? "",
      format ?? "",
      dimensions ?? "",
      frameRate ?? "",
      codec ?? "",
      isPlayable ? "1" : "0",
    ]
    .joined(separator: Self.separator)
  }

  var hasDisplayValue: Bool {
    duration != nil
      || format != nil
      || dimensions != nil
      || frameRate != nil
      || codec != nil
      || isPlayable
  }

  private static func normalized(_ duration: TimeInterval?) -> TimeInterval? {
    guard let duration, duration.isFinite, duration > 0 else {
      return nil
    }

    return duration
  }

  private static func nonEmpty(_ text: String?) -> String? {
    guard let text, !text.isEmpty else {
      return nil
    }

    return text
  }
}
