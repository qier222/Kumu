import AppKit
import SwiftUI

struct FilePathTitleView: View {
  let pathPrefix: String
  let filename: String
  let width: CGFloat
  let lineLimit: Int
  let style: FilePathTitleStyle
  @State private var measurements = FilePathTitleMeasurements()

  init(
    pathPrefix: String,
    filename: String,
    width: CGFloat,
    lineLimit: Int = 2,
    style: FilePathTitleStyle
  ) {
    self.pathPrefix = pathPrefix
    self.filename = filename
    self.width = width
    self.lineLimit = max(lineLimit, 1)
    self.style = style
  }

  init(
    pathPrefix: String,
    filename: String,
    width: CGFloat,
    lineLimit: Int = 2,
    pathFontSize: CGFloat = 13,
    pathFontWeight: Font.Weight = .regular,
    filenameFontSize: CGFloat = 13,
    filenameFontWeight: Font.Weight = .medium
  ) {
    self.init(
      pathPrefix: pathPrefix,
      filename: filename,
      width: width,
      lineLimit: lineLimit,
      style: FilePathTitleStyle(
        pathFontSize: pathFontSize,
        pathFontWeight: pathFontWeight,
        filenameFontSize: filenameFontSize,
        filenameFontWeight: filenameFontWeight
      )
    )
  }

  private var layout: FilePathTitleLayout {
    FilePathTitleLayout.make(
      pathPrefix: pathPrefix,
      filename: filename,
      titleWidth: width,
      lineLimit: lineLimit,
      measurements: measurements,
      style: style
    )
  }

  var body: some View {
    titleText
      .lineLimit(lineLimit)
      .truncationMode(.tail)
      .frame(width: width, alignment: .leading)
      .background {
        FilePathTitleMeasurementView(
          pathPrefix: pathPrefix,
          filename: filename,
          width: width,
          lineLimit: lineLimit,
          style: style
        )
        .onPreferenceChange(FilePathTitleMeasurementPreferenceKey.self) { newMeasurements in
          measurements = newMeasurements
        }
      }
  }

  private var titleText: Text {
    switch layout {
    case .pathAndFilename(let path, let filename):
      return FilePathTitleTextFactory.pathAndFilename(
        pathPrefix: path,
        filename: filename,
        style: style
      )
    case .filenameOnly:
      return FilePathTitleTextFactory.filenameText(filename, style: style)
    }
  }
}

struct FilePathTitleStyle {
  let pathFontSize: CGFloat
  let pathFontWeight: Font.Weight
  let filenameFontSize: CGFloat
  let filenameFontWeight: Font.Weight
  let pathColor: Color
  let filenameColor: Color

  init(
    pathFontSize: CGFloat = 13,
    pathFontWeight: Font.Weight = .regular,
    filenameFontSize: CGFloat = 13,
    filenameFontWeight: Font.Weight = .medium,
    pathColor: Color = .secondary,
    filenameColor: Color = .primary
  ) {
    self.pathFontSize = pathFontSize
    self.pathFontWeight = pathFontWeight
    self.filenameFontSize = filenameFontSize
    self.filenameFontWeight = filenameFontWeight
    self.pathColor = pathColor
    self.filenameColor = filenameColor
  }
}

private enum FilePathTitleLayout {
  private static let lineWidthSafetyPadding: CGFloat = 4

  case pathAndFilename(path: String, filename: String)
  case filenameOnly

  static func make(
    pathPrefix: String,
    filename: String,
    titleWidth: CGFloat,
    lineLimit: Int,
    measurements: FilePathTitleMeasurements,
    style: FilePathTitleStyle
  ) -> FilePathTitleLayout {
    guard
      let lineLimitHeight = measurements.lineLimitHeight,
      let filenameHeight = measurements.filenameHeight,
      let fullTitleHeight = measurements.fullTitleHeight
    else {
      return .filenameOnly
    }

    let maxHeight = lineLimitHeight + 0.5
    if fullTitleHeight <= maxHeight {
      return .pathAndFilename(path: pathPrefix, filename: filename)
    }

    guard filenameHeight <= maxHeight else {
      return .filenameOnly
    }

    let maxLineWidth = max(titleWidth - lineWidthSafetyPadding, 0)
    let fittingCandidates = (0...pathPrefix.count).compactMap { droppedCount -> FilePathTitleCandidate? in
      guard
        let singleLineWidth = measurements.candidateSingleLineWidths[droppedCount]
      else {
        return nil
      }

      guard singleLineWidth <= maxLineWidth * CGFloat(lineLimit) + 0.5 else {
        return nil
      }

      return FilePathTitleCandidate(droppedCount: droppedCount, singleLineWidth: singleLineWidth)
    }

    guard !fittingCandidates.isEmpty else {
      return .filenameOnly
    }

    let selectedCandidate = bestCandidate(from: fittingCandidates, titleWidth: maxLineWidth)
    let selectedPath = FilePathTitleLayout.pathDisplayText(
      pathPrefix,
      droppedCount: selectedCandidate.droppedCount
    )
    guard
      let displayText = FilePathTitleLayout.textWithLineBreaks(
        pathPrefix: selectedPath,
        filename: filename,
        totalWidth: selectedCandidate.singleLineWidth,
        maxLineWidth: maxLineWidth,
        lineLimit: lineLimit,
        style: style
      )
    else {
      return .filenameOnly
    }

    return .pathAndFilename(path: displayText.pathPrefix, filename: displayText.filename)
  }

  private static func bestCandidate(
    from candidates: [FilePathTitleCandidate],
    titleWidth: CGFloat
  ) -> FilePathTitleCandidate {
    let multiLineCandidates = candidates.filter { $0.singleLineWidth > titleWidth }
    let candidatePool = multiLineCandidates.isEmpty ? candidates : multiLineCandidates

    return candidatePool.max { lhs, rhs in
      let lhsFill = lhs.singleLineWidth
      let rhsFill = rhs.singleLineWidth

      if abs(lhsFill - rhsFill) > 0.5 {
        return lhsFill < rhsFill
      }

      return lhs.droppedCount > rhs.droppedCount
    } ?? candidates[0]
  }

  private static func textWithLineBreaks(
    pathPrefix: String,
    filename: String,
    totalWidth: CGFloat,
    maxLineWidth: CGFloat,
    lineLimit: Int,
    style: FilePathTitleStyle
  ) -> (pathPrefix: String, filename: String)? {
    guard totalWidth > maxLineWidth else {
      return (pathPrefix, filename)
    }

    guard lineLimit > 1 else {
      return (pathPrefix, filename)
    }

    guard let breakOffsets = bestBreakOffsets(
      pathPrefix: pathPrefix,
      filename: filename,
      totalWidth: totalWidth,
      maxLineWidth: maxLineWidth,
      lineLimit: lineLimit,
      style: style
    ) else {
      return nil
    }

    return textWithLineBreaks(pathPrefix: pathPrefix, filename: filename, breakOffsets: breakOffsets)
  }

  private static func bestBreakOffsets(
    pathPrefix: String,
    filename: String,
    totalWidth: CGFloat,
    maxLineWidth: CGFloat,
    lineLimit: Int,
    style: FilePathTitleStyle
  ) -> [Int]? {
    let totalCount = pathPrefix.count + filename.count
    guard totalCount > 1 else {
      return nil
    }

    var breakOffsets: [Int] = []
    var startOffset = 0
    var startWidth: CGFloat = 0

    for lineIndex in 1..<lineLimit {
      guard totalWidth - startWidth > maxLineWidth + 0.5 else {
        break
      }

      let remainingLineCount = lineLimit - lineIndex
      let remainingCapacity = maxLineWidth * CGFloat(remainingLineCount)
      let candidates = ((startOffset + 1)..<totalCount).compactMap { offset -> FilePathTitleBreakCandidate? in
        let width = prefixWidth(
          pathPrefix: pathPrefix,
          filename: filename,
          offset: offset,
          style: style
        )
        let lineWidth = width - startWidth
        let remainingWidth = totalWidth - width
        guard lineWidth <= maxLineWidth + 0.5, remainingWidth <= remainingCapacity + 0.5 else {
          return nil
        }

        return FilePathTitleBreakCandidate(offset: offset, distance: maxLineWidth - lineWidth)
      }

      guard let selectedCandidate = candidates.min(by: { lhs, rhs in
        lhs.distance < rhs.distance
      }) else {
        return nil
      }

      breakOffsets.append(selectedCandidate.offset)
      startOffset = selectedCandidate.offset
      startWidth = prefixWidth(
        pathPrefix: pathPrefix,
        filename: filename,
        offset: selectedCandidate.offset,
        style: style
      )
    }

    guard totalWidth - startWidth <= maxLineWidth + 0.5 else {
      return nil
    }

    return breakOffsets
  }

  private static func textWithLineBreaks(
    pathPrefix: String,
    filename: String,
    breakOffsets: [Int]
  ) -> (pathPrefix: String, filename: String) {
    var displayPath = pathPrefix
    var displayFilename = filename
    let pathCount = pathPrefix.count

    for breakOffset in breakOffsets.sorted(by: >) {
      if breakOffset <= pathCount {
        let breakIndex = displayPath.index(displayPath.startIndex, offsetBy: breakOffset)
        displayPath.insert("\n", at: breakIndex)
      } else {
        let filenameOffset = breakOffset - pathCount
        let breakIndex = displayFilename.index(displayFilename.startIndex, offsetBy: filenameOffset)
        displayFilename.insert("\n", at: breakIndex)
      }
    }

    return (displayPath, displayFilename)
  }

  private static func prefixWidth(
    pathPrefix: String,
    filename: String,
    offset: Int,
    style: FilePathTitleStyle
  ) -> CGFloat {
    let pathCount = pathPrefix.count
    if offset <= pathCount {
      let endIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: offset)
      return textWidth(
        String(pathPrefix[..<endIndex]),
        size: style.pathFontSize,
        weight: style.pathFontWeight.nsFontWeight
      )
    }

    let filenameOffset = offset - pathCount
    let endIndex = filename.index(filename.startIndex, offsetBy: filenameOffset)
    return textWidth(
      pathPrefix,
      size: style.pathFontSize,
      weight: style.pathFontWeight.nsFontWeight
    )
      + textWidth(
        String(filename[..<endIndex]),
        size: style.filenameFontSize,
        weight: style.filenameFontWeight.nsFontWeight
      )
  }

  private static func textWidth(_ text: String, size: CGFloat, weight: NSFont.Weight) -> CGFloat {
    let font = NSFont.systemFont(ofSize: size, weight: weight)
    return (text as NSString).size(withAttributes: [.font: font]).width
  }

  private static func pathDisplayText(_ pathPrefix: String, droppedCount: Int) -> String {
    guard droppedCount > 0 else {
      return pathPrefix
    }

    let safeDroppedCount = min(droppedCount, pathPrefix.count)
    let startIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: safeDroppedCount)
    return "...\(String(pathPrefix[startIndex...]))"
  }
}

private struct FilePathTitleCandidate {
  let droppedCount: Int
  let singleLineWidth: CGFloat
}

private struct FilePathTitleBreakCandidate {
  let offset: Int
  let distance: CGFloat
}

private struct FilePathTitleMeasurements: Equatable {
  var filenameHeight: CGFloat?
  var fullTitleHeight: CGFloat?
  var lineLimitHeight: CGFloat?
  var candidateSingleLineWidths: [Int: CGFloat] = [:]
}

private struct FilePathTitleMeasurementPreferenceKey: PreferenceKey {
  static var defaultValue = FilePathTitleMeasurements()

  static func reduce(
    value: inout FilePathTitleMeasurements,
    nextValue: () -> FilePathTitleMeasurements
  ) {
    let next = nextValue()

    if let filenameHeight = next.filenameHeight {
      value.filenameHeight = filenameHeight
    }
    if let fullTitleHeight = next.fullTitleHeight {
      value.fullTitleHeight = fullTitleHeight
    }
    if let lineLimitHeight = next.lineLimitHeight {
      value.lineLimitHeight = max(value.lineLimitHeight ?? 0, lineLimitHeight)
    }
    value.candidateSingleLineWidths.merge(next.candidateSingleLineWidths) { _, new in new }
  }
}

private struct FilePathTitleMeasurementView: View {
  let pathPrefix: String
  let filename: String
  let width: CGFloat
  let lineLimit: Int
  let style: FilePathTitleStyle

  private var pathCandidateOffsets: [Int] {
    Array(0...pathPrefix.count)
  }

  private var lineLimitSampleText: String {
    Array(repeating: "Ag", count: lineLimit).joined(separator: "\n")
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      FilePathTitleTextFactory.pathAndFilename(
        pathPrefix: pathPrefix,
        filename: filename,
        style: style
      )
      .fixedSize(horizontal: false, vertical: true)
      .frame(width: width, alignment: .leading)
      .background {
        FilePathTitleHeightReader { height in
          FilePathTitleMeasurements(fullTitleHeight: height)
        }
      }

      ForEach(pathCandidateOffsets, id: \.self) { droppedCount in
        FilePathTitleTextFactory.pathAndFilename(
          pathPrefix: pathDisplayText(droppedCount: droppedCount),
          filename: filename,
          style: style
        )
        .fixedSize(horizontal: true, vertical: false)
        .background {
          FilePathTitleSizeReader { size in
            FilePathTitleMeasurements(candidateSingleLineWidths: [droppedCount: size.width])
          }
        }
      }

      FilePathTitleTextFactory.filenameText(filename, style: style)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .background {
          FilePathTitleHeightReader { height in
            FilePathTitleMeasurements(filenameHeight: height)
          }
        }

      FilePathTitleTextFactory.pathText(lineLimitSampleText, style: style)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .background {
          FilePathTitleHeightReader { height in
            FilePathTitleMeasurements(lineLimitHeight: height)
          }
        }

      FilePathTitleTextFactory.filenameText(lineLimitSampleText, style: style)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .background {
          FilePathTitleHeightReader { height in
            FilePathTitleMeasurements(lineLimitHeight: height)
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
    return "...\(String(pathPrefix[startIndex...]))"
  }
}

private struct FilePathTitleSizeReader: View {
  let makeMeasurements: (CGSize) -> FilePathTitleMeasurements

  var body: some View {
    GeometryReader { proxy in
      Color.clear.preference(
        key: FilePathTitleMeasurementPreferenceKey.self,
        value: makeMeasurements(proxy.size)
      )
    }
  }
}

private struct FilePathTitleHeightReader: View {
  let makeMeasurements: (CGFloat) -> FilePathTitleMeasurements

  var body: some View {
    GeometryReader { proxy in
      Color.clear.preference(
        key: FilePathTitleMeasurementPreferenceKey.self,
        value: makeMeasurements(proxy.size.height)
      )
    }
  }
}

private enum FilePathTitleTextFactory {
  static func pathAndFilename(
    pathPrefix: String,
    filename: String,
    style: FilePathTitleStyle
  ) -> Text {
    var title = pathAttributedString(pathPrefix, style: style)
    title.append(filenameAttributedString(filename, style: style))
    return Text(title)
  }

  static func pathText(_ pathPrefix: String, style: FilePathTitleStyle) -> Text {
    Text(pathAttributedString(pathPrefix, style: style))
  }

  static func filenameText(_ filename: String, style: FilePathTitleStyle) -> Text {
    Text(filenameAttributedString(filename, style: style))
  }

  private static func pathAttributedString(
    _ pathPrefix: String,
    style: FilePathTitleStyle
  ) -> AttributedString {
    var title = AttributedString(pathPrefix)
    title.font = .system(size: style.pathFontSize, weight: style.pathFontWeight)
    title.foregroundColor = style.pathColor
    return title
  }

  private static func filenameAttributedString(
    _ filename: String,
    style: FilePathTitleStyle
  ) -> AttributedString {
    var title = AttributedString(filename)
    title.font = .system(size: style.filenameFontSize, weight: style.filenameFontWeight)
    title.foregroundColor = style.filenameColor
    return title
  }
}

private extension Font.Weight {
  var nsFontWeight: NSFont.Weight {
    if self == .ultraLight {
      return .ultraLight
    }
    if self == .thin {
      return .thin
    }
    if self == .light {
      return .light
    }
    if self == .regular {
      return .regular
    }
    if self == .medium {
      return .medium
    }
    if self == .semibold {
      return .semibold
    }
    if self == .bold {
      return .bold
    }
    if self == .heavy {
      return .heavy
    }
    if self == .black {
      return .black
    }
    return .regular
  }
}
