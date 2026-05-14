import AppKit
import SwiftUI

// MARK: - 内容视图

struct ClipRecordDetailTextContent: View {
  @ObservedObject private var l10n = L10n.shared

  let text: String
  let sourceAppBundleId: String?

  private var displayText: String {
    text.replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")
  }

  var body: some View {
    ClipRecordDetailPlainTextView(
      text: displayText.isEmpty ? l10n["card.detail.no_content"] : displayText,
      isPlaceholder: displayText.isEmpty,
      isMonospaced: MonospacedApps.isMonospaced(bundleId: sourceAppBundleId ?? "")
    )
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.background)
  }
}

struct ClipRecordDetailRichTextContent: View {
  @Environment(\.colorScheme) private var colorScheme

  let clipRecord: ClipRecord

  var body: some View {
    switch clipRecord.richTextFormat {
    case .html:
      let payload = htmlPayload
      ClipRecordDetailHTMLWebView(
        html: payload.html,
        backgroundColor: payload.style.background?.color,
        colorScheme: contentColorScheme(for: payload.style),
        isMonospaced: isMonospacedSource,
        usesAdaptiveDefaultForegroundColor: payload.style.usesAdaptiveDefaultForegroundColor
      )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(backgroundFill(for: payload.style.background?.color))
    case .rtf:
      if let rtfPayload {
        RTFTextView(
          attributedString: rtfPayload.attributedString,
          backgroundColor: rtfPayload.style.background?.color,
          colorScheme: contentColorScheme(for: rtfPayload.style),
          usesAdaptiveDefaultForegroundColor: rtfPayload.style.usesAdaptiveDefaultForegroundColor
        )
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(backgroundFill(for: rtfPayload.style.background?.color))
      } else {
        ClipRecordDetailTextContent(
          text: clipRecord.text ?? clipRecord.richText ?? "",
          sourceAppBundleId: clipRecord.sourceAppBundleId
        )
      }
    case nil:
      ClipRecordDetailTextContent(
        text: clipRecord.text ?? clipRecord.richText ?? "",
        sourceAppBundleId: clipRecord.sourceAppBundleId
      )
    }
  }

  private var isMonospacedSource: Bool {
    MonospacedApps.isMonospaced(bundleId: clipRecord.sourceAppBundleId ?? "")
  }

  private func backgroundFill(for color: NSColor?) -> Color {
    color.map { Color(nsColor: $0) } ?? Color.clear
  }

  private var htmlPayload: HTMLPayload {
    let content = clipRecord.richText ?? clipRecord.text ?? ""
    let convertedRichText = convertedRichText(from: content, format: .html)
    let style = convertedRichText.map {
      resolvedStyle(for: $0, richText: content, format: .html)
    } ?? explicitBackgroundStyle(for: content, format: .html)
      ?? ClipRecordRichTextResolvedStyle(
        background: nil,
        usesAdaptiveDefaultForegroundColor: false
      )

    return HTMLPayload(html: content, style: style)
  }

  private var rtfPayload: RTFPayload? {
    guard let content = clipRecord.richText,
      let convertedRichText = convertedRichText(from: content, format: .rtf)
    else {
      return nil
    }

    let style = resolvedStyle(
      for: convertedRichText,
      richText: content,
      format: .rtf
    )

    return RTFPayload(
      attributedString: convertedRichText.attributedString,
      style: style
    )
  }

  private func convertedRichText(
    from richText: String,
    format: RichTextFormat
  ) -> ConvertedRichText? {
    guard let resolvedAttributedString = ClipRecordRichTextAttributedStringResolver.attributedString(
      from: richText,
      format: format
    ) else {
      return nil
    }

    return ConvertedRichText(
      attributedString: ClipRecordRichTextFontResolver.fallbackFontAttributedString(
        from: resolvedAttributedString.value,
        richText: richText,
        format: format,
        isMonospaced: isMonospacedSource
      ),
      documentAttributes: resolvedAttributedString.documentAttributes
    )
  }

  private func resolvedStyle(
    for convertedRichText: ConvertedRichText,
    richText: String,
    format: RichTextFormat
  ) -> ClipRecordRichTextResolvedStyle {
    ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: convertedRichText.attributedString,
      richText: richText,
      format: format,
      documentAttributes: convertedRichText.documentAttributes
    )
  }

  private func explicitBackgroundStyle(
    for richText: String,
    format: RichTextFormat
  ) -> ClipRecordRichTextResolvedStyle? {
    guard let backgroundColor = ClipRecordRichTextBackgroundResolver.backgroundColor(
      for: richText,
      format: format
    ) else {
      return nil
    }

    return ClipRecordRichTextResolvedStyle(
      background: ClipRecordRichTextResolvedBackground(
        color: backgroundColor,
        usesReadabilityBackground: false,
        affectsFooterColorScheme: true
      ),
      usesAdaptiveDefaultForegroundColor: false
    )
  }

  private func contentColorScheme(for style: ClipRecordRichTextResolvedStyle) -> ColorScheme? {
    contentColorScheme(for: style.background)
      ?? (style.usesAdaptiveDefaultForegroundColor ? colorScheme : nil)
  }

  private func contentColorScheme(
    for background: ClipRecordRichTextResolvedBackground?
  ) -> ColorScheme? {
    ClipRecordRichTextThemeResolver.contentColorScheme(
      for: background?.color,
      usesReadabilityBackground: background?.usesReadabilityBackground == true
    )
  }

  private struct HTMLPayload {
    let html: String
    let style: ClipRecordRichTextResolvedStyle
  }

  private struct RTFPayload {
    let attributedString: NSAttributedString
    let style: ClipRecordRichTextResolvedStyle
  }

  private struct ConvertedRichText {
    let attributedString: NSAttributedString
    let documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]?
  }
}

enum ClipRecordRichTextFontResolver {
  static func fallbackFontAttributedString(
    from attributedString: NSAttributedString,
    richText: String? = nil,
    format: RichTextFormat? = nil,
    isMonospaced: Bool
  ) -> NSAttributedString {
    let mutableString = NSMutableAttributedString(attributedString: attributedString)
    let fullRange = NSRange(location: 0, length: mutableString.length)
    let declaredFontFamilies = declaredFontFamilies(in: richText, format: format)

    mutableString.enumerateAttribute(.font, in: fullRange) { value, range, _ in
      let sourceFont = value as? NSFont

      guard shouldUseFallbackFont(
        for: sourceFont,
        format: format,
        declaredFontFamilies: declaredFontFamilies
      ) else {
        return
      }

      mutableString.addAttribute(
        .font,
        value: fallbackFont(matching: sourceFont, isMonospaced: isMonospaced),
        range: range
      )
    }

    return mutableString
  }

  private static func shouldUseFallbackFont(
    for sourceFont: NSFont?,
    format: RichTextFormat?,
    declaredFontFamilies: Set<String>
  ) -> Bool {
    guard let sourceFont else {
      return true
    }

    guard isImporterDefaultFont(sourceFont, format: format) else {
      return false
    }

    return !declaredFontFamiliesContain(sourceFont, declaredFontFamilies: declaredFontFamilies)
  }

  private static func fallbackFont(matching sourceFont: NSFont?, isMonospaced: Bool) -> NSFont {
    let pointSize = max(sourceFont?.pointSize ?? 14, 11)
    let traits = sourceFont.map { NSFontManager.shared.traits(of: $0) } ?? []
    let weight: NSFont.Weight = traits.contains(.boldFontMask) ? .semibold : .regular
    var font =
      isMonospaced
      ? NSFont.monospacedSystemFont(ofSize: pointSize, weight: weight)
      : NSFont.systemFont(ofSize: pointSize, weight: weight)

    if traits.contains(.italicFontMask) {
      font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
    }

    return font
  }

  private static func isImporterDefaultFont(_ font: NSFont, format: RichTextFormat?) -> Bool {
    switch format {
    case .html:
      let candidates = fontFamilyCandidates(for: font)
      return candidates.contains("times") || candidates.contains("courier")
    case .rtf:
      return fontFamilyCandidates(for: font).contains("helvetica")
    case nil:
      return false
    }
  }

  private static func declaredFontFamilies(
    in richText: String?,
    format: RichTextFormat?
  ) -> Set<String> {
    guard let richText else {
      return []
    }

    switch format {
    case .html:
      return htmlDeclaredFontFamilies(in: richText)
    case .rtf:
      return rtfDeclaredFontFamilies(in: richText)
    case nil:
      return []
    }
  }

  private static func htmlDeclaredFontFamilies(in html: String) -> Set<String> {
    var families = Set<String>()
    for value in capturedGroups(pattern: #"font-family\s*:\s*([^;{}>]+)"#, in: html) {
      families.formUnion(cssFontFamilies(from: value))
    }

    for value in capturedGroups(pattern: #"<font\b[^>]*\bface\s*=\s*["']?([^"'>;]+)"#, in: html) {
      families.formUnion(cssFontFamilies(from: value))
    }

    for value in capturedGroups(pattern: #"\bfont\s*:\s*([^;{}>]+)"#, in: html) {
      families.formUnion(cssFontShorthandFamilies(from: value))
    }

    return families
  }

  private static func rtfDeclaredFontFamilies(in rtf: String) -> Set<String> {
    var families = Set<String>()
    let pattern = #"\{\\f\d+(?:\\[A-Za-z]+-?\d*\s?)*\s*([^\\{};]+);"#
    for value in capturedGroups(pattern: pattern, in: rtf) {
      if let fontFamily = normalizedFontFamilyName(value) {
        families.insert(fontFamily)
      }
    }

    return families
  }

  private static func capturedGroups(pattern: String, in string: String) -> [String] {
    guard let regularExpression = try? NSRegularExpression(
      pattern: pattern,
      options: [.caseInsensitive]
    ) else {
      return []
    }

    let range = NSRange(string.startIndex..<string.endIndex, in: string)
    return regularExpression.matches(in: string, range: range).compactMap { match in
      guard match.numberOfRanges > 1,
        let range = Range(match.range(at: 1), in: string)
      else {
        return nil
      }

      return String(string[range])
    }
  }

  private static func cssFontFamilies(from value: String) -> Set<String> {
    Set(
      value
        .split(separator: ",")
        .compactMap { normalizedFontFamilyName(String($0)) }
    )
  }

  private static func cssFontShorthandFamilies(from value: String) -> Set<String> {
    let pattern =
      #"(?i)(?:^|\s)(?:xx-small|x-small|small|medium|large|x-large|xx-large|larger|smaller|\d+(?:\.\d+)?(?:px|pt|pc|em|rem|ex|ch|vh|vw|vmin|vmax|%))(?:\s*/\s*[\d.]+(?:px|pt|pc|em|rem|ex|ch|vh|vw|vmin|vmax|%)?)?\s+(.+)$"#
    let familyValues = capturedGroups(pattern: pattern, in: value)
    guard let familyValue = familyValues.first else {
      return []
    }

    return cssFontFamilies(from: familyValue)
  }

  private static func declaredFontFamiliesContain(
    _ font: NSFont,
    declaredFontFamilies: Set<String>
  ) -> Bool {
    guard !declaredFontFamilies.isEmpty else {
      return false
    }

    let candidates = fontFamilyCandidates(for: font)
    if !candidates.isDisjoint(with: declaredFontFamilies) {
      return true
    }

    return declaredFontFamilies.contains { declaredFamily in
      candidates.contains { candidate in
        guard declaredFamily.count > 3, candidate.count > 3 else {
          return false
        }

        return declaredFamily.contains(candidate) || candidate.contains(declaredFamily)
      }
    }
  }

  private static func fontFamilyCandidates(for font: NSFont) -> Set<String> {
    Set(
      [font.familyName, font.fontName, font.displayName]
        .compactMap { $0 }
        .compactMap(normalizedFontFamilyName)
    )
  }

  private static func normalizedFontFamilyName(_ value: String) -> String? {
    let trimmed = value
      .replacingOccurrences(of: "!important", with: "", options: [.caseInsensitive])
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
      .lowercased()

    return trimmed.isEmpty ? nil : trimmed
  }
}

struct ClipRecordDetailLinkContent: View {
  @ObservedObject private var l10n = L10n.shared

  let url: URL?

  var body: some View {
    if let url {
      ClipRecordDetailURLWebView(url: url)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else {
      ClipRecordDetailPlaceholder(systemImage: "link", title: l10n["card.detail.no_content"])
    }
  }
}

struct ClipRecordDetailSingleFileContent: View {
  let file: FileRecord

  private var fileInfo: ClipRecordDetailFileInfo {
    ClipRecordDetailFileInfo(file: file)
  }

  var body: some View {
    VStack(spacing: 14) {
      Image(nsImage: FileIconProvider.finderIcon(forPath: file.path, size: 160))
        .resizable()
        .interpolation(.high)
        .scaledToFit()
        .frame(width: 160, height: 160)

      VStack(spacing: 4) {
        Text(fileInfo.filename)
          .font(.system(size: 18, weight: .semibold))
          .lineLimit(2)
          .multilineTextAlignment(.center)
          .truncationMode(.middle)

        Text(fileInfo.kind)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      .frame(maxWidth: 420)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .padding(24)
  }
}

struct ClipRecordDetailMultipleFilesContent: View {
  @ObservedObject private var l10n = L10n.shared

  let files: [FileRecord]

  var body: some View {
    if files.isEmpty {
      ClipRecordDetailPlaceholder(systemImage: "doc.on.doc", title: l10n["card.no_files"])
    } else {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          ForEach(files) { file in
            ClipRecordDetailFileRow(file: file)

            if file.id != lastFileID {
              Divider()
            }
          }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
      }
      .scrollEdgeEffectStyle(.soft, for: .vertical)
    }
  }

  private var lastFileID: FileRecord.ID? {
    files.last?.id
  }
}

private struct ClipRecordDetailFileRow: View {
  let file: FileRecord

  private var fileInfo: ClipRecordDetailFileInfo {
    ClipRecordDetailFileInfo(file: file)
  }

  var body: some View {
    HStack(alignment: .center, spacing: 10) {
      Image(nsImage: FileIconProvider.finderIcon(forPath: file.path, size: 36))
        .resizable()
        .interpolation(.high)
        .scaledToFit()
        .frame(width: 36, height: 36)

      VStack(alignment: .leading, spacing: 4) {
        Text(fileInfo.filename)
          .font(.system(size: 12, weight: .semibold))
          .lineLimit(1)
          .truncationMode(.middle)

        Text(fileInfo.path)
          .font(.system(size: 10))
          .foregroundStyle(.secondary)
          .lineLimit(2)
          .truncationMode(.middle)
          .textSelection(.enabled)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .layoutPriority(1)

      Text(fileInfo.sizeText)
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(.tertiary)
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .frame(minWidth: 68, alignment: .trailing)
    }
    .padding(.vertical, 8)
    .padding(.horizontal, 10)
  }
}

struct ClipRecordDetailImageContent: View {
  @ObservedObject private var l10n = L10n.shared

  let clipRecord: ClipRecord

  var body: some View {
    ZStack {
      ClipRecordDetailCheckerboardView()

      if let image = detailImage {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ClipRecordDetailPlaceholder(
          systemImage: "exclamationmark.triangle",
          title: l10n["card.detail.image_file_read_failed"]
        )
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var detailImage: NSImage? {
    ClipRecordDetailImageLoader.fullResolutionImage(for: clipRecord)
  }
}

struct ClipRecordDetailVideoContent: View {
  @ObservedObject private var l10n = L10n.shared

  let file: FileRecord
  let metadata: VideoFileMetadata?

  @State private var thumbnailData: Data?
  @State private var fileAccess: ClipRecordFileAccess.ScopedURL

  init(file: FileRecord, metadata: VideoFileMetadata?) {
    self.file = file
    self.metadata = metadata
    _thumbnailData = State(initialValue: VideoThumbnailCache.thumbnail(for: file))
    _fileAccess = State(
      initialValue: ClipRecordFileAccess.scopedURL(for: file, purpose: "video-detail-playback")
    )
  }

  private var fileURL: URL {
    fileAccess.url
  }

  var body: some View {
    Group {
      if metadata?.isPlayable == true {
        ClipRecordDetailAVPlayerView(url: fileURL)
          .background(.black)
      } else {
        Button {
          ClipRecordDetailWorkspace.open(fileURL)
        } label: {
          ClipRecordDetailVideoPoster(thumbnailData: thumbnailData)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(openInDefaultAppLabel))
      }
    }
    .background(.black)
    .onChange(of: file.id) {
      fileAccess.stopAccessing()
      fileAccess = ClipRecordFileAccess.scopedURL(for: file, purpose: "video-detail-playback")
      thumbnailData = VideoThumbnailCache.thumbnail(for: file)
    }
    .onAppear(perform: retainFileThumbnail)
    .onChange(of: file.videoThumbnail) {
      retainFileThumbnail()
    }
    .onReceive(
      NotificationCenter.default.publisher(for: Notifications.VideoThumbnailUpdated.name)
    ) { notification in
      guard
        let message = Notifications.VideoThumbnailUpdated.makeMessage(notification),
        message.fileID == file.id
      else {
        return
      }

      if let thumbnail = message.thumbnail {
        thumbnailData = thumbnail
      }
    }
  }

  private func retainFileThumbnail() {
    if let thumbnail = VideoThumbnailCache.thumbnail(for: file) {
      thumbnailData = thumbnail
    }
  }

  private var openInDefaultAppLabel: String {
    let appName = ClipRecordDetailWorkspace.defaultAppName(
      for: fileURL,
      fallback: l10n["card.detail.player_app"]
    )
    return String(format: l10n["card.detail.open_in_app"], appName)
  }
}

private struct ClipRecordDetailVideoPoster: View {
  let thumbnailData: Data?

  var body: some View {
    ZStack {
      Color.black

      if let thumbnailData,
        let thumbnail = NSImage(data: thumbnailData)
      {
        Image(nsImage: thumbnail)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }

      Image(systemName: "play.circle.fill")
        .font(.system(size: 46, weight: .semibold))
        .foregroundStyle(.white)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct ClipRecordDetailColorContent: View {
  let clipRecord: ClipRecord

  private var displayColor: Color {
    ColorUtils.stringToColor(clipRecord.color ?? "")
      ?? ColorUtils.stringToColor(clipRecord.text ?? "")
      ?? Color.secondary.opacity(0.25)
  }

  var body: some View {
    displayColor
      .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct ClipRecordDetailPlaceholder: View {
  let systemImage: String
  let title: String

  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: systemImage)
        .font(.system(size: 30, weight: .medium))

      Text(title)
        .font(.caption)
    }
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

private struct ClipRecordDetailCheckerboardView: View {
  @Environment(\.colorScheme) private var colorScheme

  private let squareSize: CGFloat = 8

  var body: some View {
    Canvas { context, size in
      let columns = Int(ceil(size.width / squareSize))
      let rows = Int(ceil(size.height / squareSize))

      for row in 0..<rows {
        for column in 0..<columns where (row + column).isMultiple(of: 2) {
          let rect = CGRect(
            x: CGFloat(column) * squareSize,
            y: CGFloat(row) * squareSize,
            width: squareSize,
            height: squareSize
          )
          context.fill(Path(rect), with: .color(checkerColor))
        }
      }
    }
  }

  private var checkerColor: Color {
    colorScheme == .light ? .black.opacity(0.04) : .white.opacity(0.06)
  }
}

private struct ClipRecordDetailFileInfo {
  let filename: String
  let path: String
  let kind: String
  let sizeText: String

  init(file: FileRecord) {
    let url = FileUtils.normalizedFileURL(fromPath: file.path)
    let values = try? url.resourceValues(forKeys: [
      .localizedTypeDescriptionKey
    ])

    filename = FileUtils.filename(of: url)
    path = url.path
    kind = values?.localizedTypeDescription ?? Self.fallbackKind(for: file, url: url)
    sizeText = DataSizeUtils.formatBytesToReadableSize(file.size)
  }

  private static func fallbackKind(for file: FileRecord, url: URL) -> String {
    if file.isDirectory {
      return L10n.shared["card.title_folder"]
    }

    let fileExtension = FileUtils.fileExtension(of: url).uppercased()
    return fileExtension.isEmpty
      ? L10n.shared["card.title_file"]
      : String(format: L10n.shared["card.title_file_with_format"], fileExtension)
  }
}
