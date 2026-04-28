import AppKit
import SwiftUI

struct SingleVideoFileCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord
  let file: FileRecord
  let icon: String
  let filename: String
  let pathPrefix: String
  let fileExtension: String?
  @State private var videoThumbnail: Data?
  @State private var videoDuration: TimeInterval?

  private var title: String {
    let videoTitle = L10n.shared["card.title_video"]
    guard let fileExtension else {
      return videoTitle
    }
    return "\(fileExtension) \(videoTitle)"
  }

  init(clipRecord: ClipRecord) {
    let file = clipRecord.files![0]
    let url = FileUtils.normalizedFileURL(fromPath: file.path)
    let ext = FileUtils.fileExtension(of: url)

    self.clipRecord = clipRecord
    self.file = file
    self.icon = FileIconProvider.icon(for: ext)
    self.filename = FileUtils.filename(of: url)
    self.pathPrefix = SingleVideoFileCardView.pathPrefix(for: url)
    self.fileExtension = ext.isEmpty ? nil : ext.uppercased()
    _videoThumbnail = State(initialValue: file.videoThumbnail)
    _videoDuration = State(initialValue: file.videoDuration)
  }

  private static func pathPrefix(for url: URL) -> String {
    let directoryPath = url.deletingLastPathComponent().path
    return directoryPath == "/" ? "/" : "\(directoryPath)/"
  }

  var body: some View {
    VStack(spacing: 0) {
      VideoPathTitleView(pathPrefix: pathPrefix, filename: filename)

      if let thumbnail = videoThumbnail ?? file.videoThumbnail,
        let nsImage = NSImage(data: thumbnail)
      {
        VideoCoverView(image: nsImage, duration: videoDuration ?? file.videoDuration)
          .padding(.top, 8)
      } else {
        Image(systemName: icon)
          .font(.system(size: 56))
          .padding(.top, 20)
          .foregroundColor(.secondary)
      }
    }
    .padding(.horizontal, 10)
    .padding(.top, 8)
    .frame(maxWidth: .infinity)
    .onReceive(
      NotificationCenter.default.publisher(for: Notifications.VideoThumbnailUpdated.name)
    ) {
      notification in
      guard
        let message = Notifications.VideoThumbnailUpdated.makeMessage(notification),
        message.recordID == clipRecord.id,
        message.fileID == file.id
      else {
        return
      }

      if let thumbnail = message.thumbnail {
        videoThumbnail = thumbnail
      }
      if let duration = message.duration {
        videoDuration = duration
      }
    }

    VStack {
      Spacer()

      CardBottomView(
        clipRecord: clipRecord,
        title: title,
        extraInfo: DataSizeUtils.formatBytesToReadableSize(file.size),
      )
    }
  }
}

private struct VideoPathTitleView: View {
  let pathPrefix: String
  let filename: String
  @State private var measurements = VideoTitleMeasurements()

  private var layout: VideoTitleLayout {
    VideoTitleLayout.make(
      pathPrefix: pathPrefix,
      filename: filename,
      titleWidth: UISizes.CardContentWidth,
      measurements: measurements
    )
  }

  var body: some View {
    titleText
      .lineLimit(2)
      .truncationMode(.tail)
      .frame(width: UISizes.CardContentWidth, alignment: .leading)
      .background {
        VideoTitleMeasurementView(
          pathPrefix: pathPrefix,
          filename: filename,
          width: UISizes.CardContentWidth
        )
        .onPreferenceChange(VideoTitleMeasurementPreferenceKey.self) { newMeasurements in
          measurements = newMeasurements
        }
      }
  }

  private var titleText: Text {
    switch layout {
    case .pathAndFilename(let path, let filename):
      return VideoTitleTextFactory.pathAndFilename(pathPrefix: path, filename: filename)
    case .filenameOnly:
      return VideoTitleTextFactory.filenameText(filename)
    }
  }
}

private enum VideoTitleLayout {
  private static let lineWidthSafetyPadding: CGFloat = 4

  case pathAndFilename(path: String, filename: String)
  case filenameOnly

  static func make(
    pathPrefix: String,
    filename: String,
    titleWidth: CGFloat,
    measurements: VideoTitleMeasurements
  ) -> VideoTitleLayout {
    guard
      let twoLineHeight = measurements.twoLineHeight,
      let filenameHeight = measurements.filenameHeight,
      let fullTitleHeight = measurements.fullTitleHeight
    else {
      return .filenameOnly
    }

    let maxHeight = twoLineHeight + 0.5
    if fullTitleHeight <= maxHeight {
      return .pathAndFilename(path: pathPrefix, filename: filename)
    }

    guard filenameHeight <= maxHeight else {
      return .filenameOnly
    }

    let maxLineWidth = max(titleWidth - lineWidthSafetyPadding, 0)
    let fittingCandidates = (0...pathPrefix.count).compactMap { droppedCount -> VideoTitleCandidate? in
      guard
        let singleLineWidth = measurements.candidateSingleLineWidths[droppedCount]
      else {
        return nil
      }

      guard singleLineWidth <= maxLineWidth * 2 + 0.5 else {
        return nil
      }

      return VideoTitleCandidate(droppedCount: droppedCount, singleLineWidth: singleLineWidth)
    }

    guard !fittingCandidates.isEmpty else {
      return .filenameOnly
    }

    let selectedCandidate = bestCandidate(from: fittingCandidates, titleWidth: maxLineWidth)
    let selectedPath = VideoTitleLayout.pathDisplayText(
      pathPrefix,
      droppedCount: selectedCandidate.droppedCount
    )
    guard
      let displayText = VideoTitleLayout.forceLineBreak(
        pathPrefix: selectedPath,
        filename: filename,
        totalWidth: selectedCandidate.singleLineWidth,
        maxLineWidth: maxLineWidth
      )
    else {
      return .filenameOnly
    }

    return .pathAndFilename(path: displayText.pathPrefix, filename: displayText.filename)
  }

  private static func bestCandidate(
    from candidates: [VideoTitleCandidate],
    titleWidth: CGFloat
  ) -> VideoTitleCandidate {
    let multiLineCandidates = candidates.filter { $0.singleLineWidth > titleWidth }
    let candidatePool = multiLineCandidates.isEmpty ? candidates : multiLineCandidates

    return candidatePool.max { lhs, rhs in
      let lhsFill = min(lhs.singleLineWidth, titleWidth * 2)
      let rhsFill = min(rhs.singleLineWidth, titleWidth * 2)

      if abs(lhsFill - rhsFill) > 0.5 {
        return lhsFill < rhsFill
      }

      return lhs.droppedCount > rhs.droppedCount
    } ?? candidates[0]
  }

  private static func forceLineBreak(
    pathPrefix: String,
    filename: String,
    totalWidth: CGFloat,
    maxLineWidth: CGFloat
  ) -> (pathPrefix: String, filename: String)? {
    guard totalWidth > maxLineWidth else {
      return (pathPrefix, filename)
    }

    let targetFirstLineWidth = max(totalWidth - maxLineWidth, 0)
    guard let breakOffset = bestBreakOffset(
      pathPrefix: pathPrefix,
      filename: filename,
      targetFirstLineWidth: targetFirstLineWidth,
      maxLineWidth: maxLineWidth
    ) else {
      return nil
    }

    return textWithLineBreak(pathPrefix: pathPrefix, filename: filename, breakOffset: breakOffset)
  }

  private static func bestBreakOffset(
    pathPrefix: String,
    filename: String,
    targetFirstLineWidth: CGFloat,
    maxLineWidth: CGFloat
  ) -> Int? {
    let totalCount = pathPrefix.count + filename.count
    guard totalCount > 1 else {
      return nil
    }

    return (1..<totalCount).compactMap { offset -> VideoTitleBreakCandidate? in
      let width = prefixWidth(pathPrefix: pathPrefix, filename: filename, offset: offset)
      guard width >= targetFirstLineWidth, width <= maxLineWidth else {
        return nil
      }

      return VideoTitleBreakCandidate(offset: offset, distance: width - targetFirstLineWidth)
    }
    .min { lhs, rhs in
      lhs.distance < rhs.distance
    }?
    .offset
  }

  private static func textWithLineBreak(
    pathPrefix: String,
    filename: String,
    breakOffset: Int
  ) -> (pathPrefix: String, filename: String) {
    let pathCount = pathPrefix.count
    if breakOffset <= pathCount {
      let breakIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: breakOffset)
      let pathBeforeBreak = String(pathPrefix[..<breakIndex])
      let pathAfterBreak = String(pathPrefix[breakIndex...])
      return ("\(pathBeforeBreak)\n\(pathAfterBreak)", filename)
    }

    let filenameOffset = breakOffset - pathCount
    let breakIndex = filename.index(filename.startIndex, offsetBy: filenameOffset)
    let filenameBeforeBreak = String(filename[..<breakIndex])
    let filenameAfterBreak = String(filename[breakIndex...])
    return (pathPrefix, "\(filenameBeforeBreak)\n\(filenameAfterBreak)")
  }

  private static func prefixWidth(pathPrefix: String, filename: String, offset: Int) -> CGFloat {
    let pathCount = pathPrefix.count
    if offset <= pathCount {
      let endIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: offset)
      return textWidth(String(pathPrefix[..<endIndex]), weight: .regular)
    }

    let filenameOffset = offset - pathCount
    let endIndex = filename.index(filename.startIndex, offsetBy: filenameOffset)
    return textWidth(pathPrefix, weight: .regular)
      + textWidth(String(filename[..<endIndex]), weight: .medium)
  }

  private static func textWidth(_ text: String, weight: NSFont.Weight) -> CGFloat {
    let font = NSFont.systemFont(ofSize: 13, weight: weight)
    return (text as NSString).size(withAttributes: [.font: font]).width
  }

  private static func pathDisplayText(_ pathPrefix: String, droppedCount: Int) -> String {
    guard droppedCount > 0 else {
      return pathPrefix
    }

    let safeDroppedCount = min(droppedCount, pathPrefix.count)
    let startIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: safeDroppedCount)
    return "..." + String(pathPrefix[startIndex...])
  }
}

private struct VideoTitleCandidate {
  let droppedCount: Int
  let singleLineWidth: CGFloat
}

private struct VideoTitleBreakCandidate {
  let offset: Int
  let distance: CGFloat
}

private struct VideoTitleMeasurements: Equatable {
  var filenameHeight: CGFloat?
  var fullTitleHeight: CGFloat?
  var twoLineHeight: CGFloat?
  var candidateSingleLineWidths: [Int: CGFloat] = [:]
}

private struct VideoTitleMeasurementPreferenceKey: PreferenceKey {
  static var defaultValue = VideoTitleMeasurements()

  static func reduce(value: inout VideoTitleMeasurements, nextValue: () -> VideoTitleMeasurements) {
    let next = nextValue()

    if let filenameHeight = next.filenameHeight {
      value.filenameHeight = filenameHeight
    }
    if let fullTitleHeight = next.fullTitleHeight {
      value.fullTitleHeight = fullTitleHeight
    }
    if let twoLineHeight = next.twoLineHeight {
      value.twoLineHeight = twoLineHeight
    }
    value.candidateSingleLineWidths.merge(next.candidateSingleLineWidths) { _, new in new }
  }
}

private struct VideoTitleMeasurementView: View {
  let pathPrefix: String
  let filename: String
  let width: CGFloat

  private var pathCandidateOffsets: [Int] {
    Array(0...pathPrefix.count)
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      VideoTitleTextFactory.pathAndFilename(pathPrefix: pathPrefix, filename: filename)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .background {
          VideoTitleHeightReader { height in
            VideoTitleMeasurements(fullTitleHeight: height)
          }
        }

      ForEach(pathCandidateOffsets, id: \.self) { droppedCount in
        VideoTitleTextFactory.pathAndFilename(
          pathPrefix: pathDisplayText(droppedCount: droppedCount),
          filename: filename
        )
        .fixedSize(horizontal: true, vertical: false)
        .background {
          VideoTitleSizeReader { size in
            VideoTitleMeasurements(candidateSingleLineWidths: [droppedCount: size.width])
          }
        }
      }

      VideoTitleTextFactory.filenameText(filename)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .background {
          VideoTitleHeightReader { height in
            VideoTitleMeasurements(filenameHeight: height)
          }
        }

      VideoTitleTextFactory.filenameText("Ag\nAg")
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .background {
          VideoTitleHeightReader { height in
            VideoTitleMeasurements(twoLineHeight: height)
          }
        }
    }
    .frame(width: width, alignment: .topLeading)
    .opacity(0)
    .accessibilityHidden(true)
  }

  private func pathDisplayText(droppedCount: Int) -> String {
    guard droppedCount > 0 else {
      return pathPrefix
    }

    let safeDroppedCount = min(droppedCount, pathPrefix.count)
    let startIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: safeDroppedCount)
    return "..." + String(pathPrefix[startIndex...])
  }
}

private struct VideoTitleSizeReader: View {
  let makeMeasurements: (CGSize) -> VideoTitleMeasurements

  var body: some View {
    GeometryReader { proxy in
      Color.clear.preference(
        key: VideoTitleMeasurementPreferenceKey.self,
        value: makeMeasurements(proxy.size)
      )
    }
  }
}

private struct VideoTitleHeightReader: View {
  let makeMeasurements: (CGFloat) -> VideoTitleMeasurements

  var body: some View {
    GeometryReader { proxy in
      Color.clear.preference(
        key: VideoTitleMeasurementPreferenceKey.self,
        value: makeMeasurements(proxy.size.height)
      )
    }
  }
}

private enum VideoTitleTextFactory {
  static func pathAndFilename(pathPrefix: String, filename: String) -> Text {
    var title = AttributedString(pathPrefix)
    title.font = .system(size: 13, weight: .regular)
    title.foregroundColor = .secondary

    var filenameText = AttributedString(filename)
    filenameText.font = .system(size: 13, weight: .medium)
    filenameText.foregroundColor = .primary

    title.append(filenameText)
    return Text(title)
  }

  static func filenameText(_ filename: String) -> Text {
    var title = AttributedString(filename)
    title.font = .system(size: 13, weight: .medium)
    title.foregroundColor = .primary
    return Text(title)
  }
}

private struct VideoCoverView: View {
  private let coverHeight: CGFloat = 128

  let image: NSImage
  let duration: TimeInterval?

  var body: some View {
    ZStack {
      Color.black

      Image(nsImage: image)
        .resizable()
        .scaledToFit()
        .frame(width: UISizes.CardContentWidth, height: coverHeight)

      VideoDurationBadge(duration: duration)
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }
    .frame(width: UISizes.CardContentWidth, height: coverHeight)
    .clipShape(.rect(cornerRadius: 6))
  }
}

private struct VideoDurationBadge: View {
  let duration: TimeInterval?

  var body: some View {
    HStack(spacing: 2) {
      Image(systemName: "video")
        .font(.system(size: 9, weight: .bold))
      Text(VideoDurationFormatter.string(from: duration))
        .font(.system(size: 9, weight: .semibold))
        .monospacedDigit()
    }
    .foregroundStyle(.white)
    .padding(.vertical, 4)
    .padding(.horizontal, 6)
    .background {
      RoundedRectangle(cornerRadius: 99, style: .continuous)
        .fill(.black.opacity(0.4))
    }
  }
}

private enum VideoDurationFormatter {
  static func string(from duration: TimeInterval?) -> String {
    guard let duration, duration.isFinite, duration > 0 else {
      return "--:--"
    }

    let totalSeconds = max(Int(duration.rounded()), 0)
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60

    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }

    return String(format: "%d:%02d", minutes, seconds)
  }
}
