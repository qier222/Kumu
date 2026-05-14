import AppKit
import Logging
import SwiftUI
import SwiftSoup

// MARK: - 展示数据

struct ClipRecordDetailPresentation {
  static func title(for record: ClipRecord) -> String {
    switch record.type {
    case .text:
      return L10n.shared["card.title_text"]
    case .richText:
      return L10n.shared["card.title_rich_text"]
    case .link:
      return L10n.shared["card.title_link"]
    case .image:
      return imageTitle(for: record)
    case .files:
      return filesTitle(for: record)
    case .video:
      return videoTitle(for: record)
    case .color:
      return L10n.shared["card.title_color"]
    }
  }

  private static func imageTitle(for record: ClipRecord) -> String {
    if let format = ClipRecordDetailFooterFormatter.imageFormat(for: record) {
      return String(format: L10n.shared["card.title_image_with_format"], format)
    }

    return L10n.shared["card.title_image"]
  }

  private static func filesTitle(for record: ClipRecord) -> String {
    let files = record.files ?? []
    if files.count > 1 {
      return String.localizedStringWithFormat(
        L10n.shared["card.title_files_with_count"],
        Int64(files.count)
      )
    }

    guard let file = files.first else {
      return L10n.shared["card.title_file"]
    }

    if file.isDirectory {
      return L10n.shared["card.title_folder"]
    }

    let fileExtension = FileUtils.fileExtension(of: FileUtils.normalizedFileURL(fromPath: file.path))
      .uppercased()

    guard !fileExtension.isEmpty else {
      return L10n.shared["card.title_file"]
    }

    return String(format: L10n.shared["card.title_file_with_format"], fileExtension)
  }

  private static func videoTitle(for record: ClipRecord) -> String {
    guard let file = record.files?.first else {
      return L10n.shared["card.title_video"]
    }

    let fileExtension = FileUtils.fileExtension(of: FileUtils.normalizedFileURL(fromPath: file.path))
      .uppercased()

    guard !fileExtension.isEmpty else {
      return L10n.shared["card.title_video"]
    }

    return String(format: L10n.shared["card.title_video_with_format"], fileExtension)
  }
}

struct ClipRecordDetailAction {
  let title: String
  let perform: () -> Void

  static func make(for record: ClipRecord) -> ClipRecordDetailAction? {
    switch record.type {
    case .link:
      guard let url = ClipRecordDetailURLResolver.webURL(from: record.text) else {
        return nil
      }

      let browserName = ClipRecordDetailWorkspace.defaultAppName(
        for: url,
        fallback: L10n.shared["card.detail.browser_app"]
      )
      return .init(title: String(format: L10n.shared["card.detail.open_in_app"], browserName)) {
        ClipRecordDetailWorkspace.open(url)
      }
    case .files:
      let fileReferences = (record.files ?? []).map { ClipRecordDetailFileReference(file: $0) }
      guard !fileReferences.isEmpty else { return nil }
      return .init(title: L10n.shared["card.detail.reveal_in_finder"]) {
        if ClipRecordDetailWorkspace.reveal(fileReferences) {
          Services.shared.mainWindowManager.hide(animated: false)
        }
      }
    case .image:
      guard let fileReference = ClipRecordDetailImageSource.originalFileReference(for: record) else {
        return nil
      }

      return .init(title: L10n.shared["card.detail.reveal_in_finder"]) {
        if ClipRecordDetailWorkspace.reveal([fileReference]) {
          Services.shared.mainWindowManager.hide(animated: false)
        }
      }
    case .video:
      guard let file = record.files?.first else {
        return nil
      }

      let fileReference = ClipRecordDetailFileReference(file: file)
      let url = fileReference.normalizedURL
      let playerName = ClipRecordDetailWorkspace.defaultAppName(
        for: url,
        fallback: L10n.shared["card.detail.player_app"]
      )
      return .init(title: String(format: L10n.shared["card.detail.open_in_app"], playerName)) {
        ClipRecordDetailWorkspace.open(fileReference)
      }
    case .text, .richText, .color:
      return nil
    }
  }
}

struct ClipRecordRichTextResolvedAttributedString {
  let value: NSAttributedString
  let documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]?
}

enum ClipRecordRichTextAttributedStringResolver {
  static func attributedString(
    from richText: String,
    format: RichTextFormat
  ) -> ClipRecordRichTextResolvedAttributedString? {
    guard let data = richText.data(using: .utf8) else {
      return nil
    }

    var documentAttributes: NSDictionary?
    let documentType: NSAttributedString.DocumentType =
      switch format {
      case .rtf:
        .rtf
      case .html:
        .html
      }

    guard
      let attributedString = try? NSAttributedString(
        data: data,
        options: [.documentType: documentType],
        documentAttributes: &documentAttributes
      )
    else {
      return nil
    }

    return ClipRecordRichTextResolvedAttributedString(
      value: attributedString,
      documentAttributes: documentAttributes as? [NSAttributedString.DocumentAttributeKey: Any]
    )
  }
}

struct ClipRecordRichTextResolvedBackground {
  let color: NSColor
  let usesReadabilityBackground: Bool
  let affectsFooterColorScheme: Bool
}

struct ClipRecordRichTextResolvedStyle {
  let background: ClipRecordRichTextResolvedBackground?
  let usesAdaptiveDefaultForegroundColor: Bool
}

enum ClipRecordRichTextBackgroundResolver {
  private static let dominantCoverageThreshold = 0.8
  private static let inlineHTMLBackgroundTagNames: Set<String> = [
    "a", "abbr", "b", "bdi", "bdo", "cite", "code", "data", "dfn", "em", "font", "i", "kbd",
    "mark", "q", "rp", "rt", "ruby", "s", "samp", "small", "span", "strong", "sub", "sup",
    "time", "u", "var", "wbr",
  ]

  static func backgroundColor(for richText: String, format: RichTextFormat) -> NSColor? {
    explicitBackground(for: richText, format: format)?.color
  }

  static func backgroundColor(
    in attributedString: NSAttributedString,
    documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]? = nil
  ) -> NSColor? {
    attributedBackground(
      in: attributedString,
      documentAttributes: documentAttributes
    )?.color
  }

  private static func attributedBackground(
    in attributedString: NSAttributedString,
    documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]? = nil,
    dominantBackgroundAffectsFooter: Bool = false
  ) -> ClipRecordRichTextResolvedBackground? {
    if let documentColor = documentAttributes?[.backgroundColor] as? NSColor,
      let color = visibleColor(from: documentColor)
    {
      return ClipRecordRichTextResolvedBackground(
        color: color,
        usesReadabilityBackground: false,
        affectsFooterColorScheme: true
      )
    }

    return dominantAttributedBackgroundColor(in: attributedString).map {
      ClipRecordRichTextResolvedBackground(
        color: $0,
        usesReadabilityBackground: false,
        affectsFooterColorScheme: dominantBackgroundAffectsFooter
      )
    }
  }

  static func resolvedStyle(
    for attributedString: NSAttributedString,
    richText: String,
    format: RichTextFormat,
    documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]? = nil
  ) -> ClipRecordRichTextResolvedStyle {
    if let explicitBackground = explicitBackground(
      for: attributedString,
      richText: richText,
      format: format,
      documentAttributes: documentAttributes
    ) {
      return ClipRecordRichTextResolvedStyle(
        background: explicitBackground,
        usesAdaptiveDefaultForegroundColor: false
      )
    }

    let hasDeclaredTextColor = ClipRecordRichTextTextColorResolver.hasDeclaredTextColor(
      in: richText,
      format: format
    )
    if !hasDeclaredTextColor
      && !ClipRecordRichTextReadabilityResolver.hasForegroundColor(in: attributedString)
    {
      return ClipRecordRichTextResolvedStyle(
        background: nil,
        usesAdaptiveDefaultForegroundColor: true
      )
    }

    guard
      let readabilityBackgroundColor = ClipRecordRichTextReadabilityResolver.backgroundColor(
        for: attributedString,
        usesDefaultForegroundColorWhenMissing: hasDeclaredTextColor
      )
    else {
      return ClipRecordRichTextResolvedStyle(
        background: nil,
        usesAdaptiveDefaultForegroundColor: false
      )
    }

    return ClipRecordRichTextResolvedStyle(
      background: ClipRecordRichTextResolvedBackground(
        color: readabilityBackgroundColor,
        usesReadabilityBackground: true,
        affectsFooterColorScheme: true
      ),
      usesAdaptiveDefaultForegroundColor: false
    )
  }

  static func resolvedBackground(
    for attributedString: NSAttributedString,
    richText: String,
    format: RichTextFormat,
    documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]? = nil
  ) -> ClipRecordRichTextResolvedBackground? {
    resolvedStyle(
      for: attributedString,
      richText: richText,
      format: format,
      documentAttributes: documentAttributes
    ).background
  }

  static func cssString(for color: NSColor?) -> String? {
    guard let color,
      let sRGBColor = ClipRecordRichTextColorMetrics.sRGBColor(from: color),
      sRGBColor.alphaComponent > 0.01
    else {
      return nil
    }

    return ColorUtils.rgbaString(from: sRGBColor)
  }

  private static func explicitBackground(
    for attributedString: NSAttributedString,
    richText: String,
    format: RichTextFormat,
    documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]?
  ) -> ClipRecordRichTextResolvedBackground? {
    switch format {
    case .rtf:
      return attributedBackground(
        in: attributedString,
        documentAttributes: documentAttributes,
        dominantBackgroundAffectsFooter: true
      )
    case .html:
      return explicitBackground(
        for: richText,
        format: format
      )
        ?? attributedBackground(
          in: attributedString,
          documentAttributes: documentAttributes
        )
    }
  }

  private static func explicitBackground(
    for richText: String,
    format: RichTextFormat
  ) -> ClipRecordRichTextResolvedBackground? {
    switch format {
    case .rtf:
      return rtfBackground(in: richText)
    case .html:
      return htmlBackground(in: richText)
    }
  }

  private static func rtfBackground(in richText: String) -> ClipRecordRichTextResolvedBackground? {
    guard let attributedString = ClipRecordRichTextAttributedStringResolver.attributedString(
      from: richText,
      format: .rtf
    ) else {
      return nil
    }

    return attributedBackground(
      in: attributedString.value,
      documentAttributes: attributedString.documentAttributes,
      dominantBackgroundAffectsFooter: true
    )
  }

  private static func dominantAttributedBackgroundColor(
    in attributedString: NSAttributedString
  ) -> NSColor? {
    let totalLength = meaningfulCharacterCount(in: attributedString.string)
    guard totalLength > 0 else {
      return nil
    }

    let fullRange = NSRange(location: 0, length: attributedString.length)
    var coverages: [String: BackgroundCoverage] = [:]
    attributedString.enumerateAttribute(.backgroundColor, in: fullRange) { value, range, _ in
      guard let nsColor = value as? NSColor,
        let color = visibleColor(from: nsColor)
      else {
        return
      }

      let length = meaningfulCharacterCount(in: attributedString.string, range: range)
      guard length > 0 else {
        return
      }

      let key = colorKey(for: color)
      var coverage = coverages[key] ?? BackgroundCoverage(color: color, length: 0)
      coverage.length += length
      coverages[key] = coverage
    }

    guard let dominantCoverage = coverages.values.max(by: { $0.length < $1.length }) else {
      return nil
    }

    let minimumLength = Int(ceil(Double(totalLength) * dominantCoverageThreshold))
    guard dominantCoverage.length >= minimumLength else {
      return nil
    }

    return dominantCoverage.color
  }

  private static func htmlBackground(in html: String) -> ClipRecordRichTextResolvedBackground? {
    guard let document = try? SwiftSoup.parse(html) else {
      return fallbackCSSBackgroundColor(in: html).map {
        ClipRecordRichTextResolvedBackground(
          color: $0,
          usesReadabilityBackground: false,
          affectsFooterColorScheme: false
        )
      }
    }

    if let color = pageLevelInlineBackgroundColor(in: document) {
      return ClipRecordRichTextResolvedBackground(
        color: color,
        usesReadabilityBackground: false,
        affectsFooterColorScheme: true
      )
    }

    if let color = pageLevelStyleBackgroundColor(in: document) {
      return ClipRecordRichTextResolvedBackground(
        color: color,
        usesReadabilityBackground: false,
        affectsFooterColorScheme: true
      )
    }

    if let background = dominantElementBackground(in: document) {
      return background
    }

    return nil
  }

  private static func pageLevelInlineBackgroundColor(in document: Document) -> NSColor? {
    for selector in ["body", "html"] {
      guard let element = try? document.select(selector).first() else {
        continue
      }

      if let color = inlineBackgroundColor(in: element) {
        return color
      }
    }

    return nil
  }

  private static func pageLevelStyleBackgroundColor(in document: Document) -> NSColor? {
    guard let styleElements = try? document.select("style").array() else {
      return nil
    }

    for styleElement in styleElements {
      guard let css = try? styleElement.html(),
        let color = pageLevelStyleBackgroundColor(inCSS: css)
      else {
        continue
      }

      return color
    }

    return nil
  }

  private static func dominantElementBackground(
    in document: Document
  ) -> ClipRecordRichTextResolvedBackground? {
    guard let elements = try? document.select("[style]").array() else {
      return nil
    }

    let documentText = (try? document.text()) ?? ""
    let totalLength = meaningfulCharacterCount(in: documentText)
    guard totalLength > 0 else {
      return nil
    }

    let minimumLength = Int(ceil(Double(totalLength) * dominantCoverageThreshold))
    var coverages: [String: ElementBackgroundCoverage] = [:]
    for element in elements {
      guard let color = inlineBackgroundColor(in: element) else {
        continue
      }

      let text = (try? element.text()) ?? ""
      let length = meaningfulCharacterCount(in: text)
      guard length > 0 else {
        continue
      }

      let affectsFooterColorScheme = elementBackgroundAffectsFooterColorScheme(element)
      let key = "\(colorKey(for: color))-\(affectsFooterColorScheme)"
      var coverage = coverages[key] ?? ElementBackgroundCoverage(
        color: color,
        length: 0,
        affectsFooterColorScheme: affectsFooterColorScheme
      )
      coverage.length += length
      coverages[key] = coverage
    }

    guard let dominantCoverage = coverages.values.max(by: { $0.length < $1.length }),
      dominantCoverage.length >= minimumLength
    else {
      return nil
    }

    return ClipRecordRichTextResolvedBackground(
      color: dominantCoverage.color,
      usesReadabilityBackground: false,
      affectsFooterColorScheme: dominantCoverage.affectsFooterColorScheme
    )
  }

  private static func elementBackgroundAffectsFooterColorScheme(_ element: Element) -> Bool {
    !isInlineHTMLBackgroundElement(element)
  }

  private static func isInlineHTMLBackgroundElement(_ element: Element) -> Bool {
    if let display = inlineStyleValue(named: "display", in: element) {
      let normalizedDisplay = display
        .replacingOccurrences(of: "!important", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .lowercased()

      if normalizedDisplay.hasPrefix("inline") {
        return true
      }

      if ["block", "flow-root", "flex", "grid", "table", "list-item"].contains(normalizedDisplay) {
        return false
      }
    }

    return inlineHTMLBackgroundTagNames.contains(element.tagName().lowercased())
  }

  private static func inlineBackgroundColor(in element: Element) -> NSColor? {
    if let style = try? element.attr("style"),
      let color = backgroundColor(inStyleDeclaration: style)
    {
      return color
    }

    if let background = try? element.attr("bgcolor"),
      let color = cssColor(from: background)
    {
      return color
    }

    return nil
  }

  private static func inlineStyleValue(named name: String, in element: Element) -> String? {
    guard let style = try? element.attr("style") else {
      return nil
    }

    return styleDeclarationValue(
      named: name,
      in: style.split(separator: ";").map(String.init)
    )
  }

  private static func pageLevelStyleBackgroundColor(inCSS css: String) -> NSColor? {
    guard let expression = try? NSRegularExpression(pattern: "(?is)([^{}]+)\\{([^}]*)\\}") else {
      return nil
    }

    let range = NSRange(css.startIndex..., in: css)
    for match in expression.matches(in: css, range: range) {
      guard let selectorsRange = Range(match.range(at: 1), in: css),
        let declarationsRange = Range(match.range(at: 2), in: css)
      else {
        continue
      }

      let selectors = css[selectorsRange].split(separator: ",").map {
        $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      }
      guard selectors.contains(where: isPageLevelBackgroundSelector) else {
        continue
      }

      if let color = backgroundColor(inStyleDeclaration: String(css[declarationsRange])) {
        return color
      }
    }

    return nil
  }

  private static func isPageLevelBackgroundSelector(_ selector: String) -> Bool {
    ["body", "html", ":root"].contains(selector)
  }

  private static func fallbackCSSBackgroundColor(in html: String) -> NSColor? {
    let pattern = "(?is)background(?:-color)?\\s*:\\s*([^;\"']+)"
    guard let match = firstMatch(in: html, pattern: pattern) else {
      return nil
    }

    return cssColor(from: match)
  }

  private static func backgroundColor(inStyleDeclaration style: String) -> NSColor? {
    let declarations = style.split(separator: ";").map(String.init)
    if let color = backgroundColor(named: "background-color", in: declarations) {
      return color
    }

    return backgroundColor(named: "background", in: declarations)
  }

  private static func backgroundColor(named name: String, in declarations: [String]) -> NSColor? {
    guard let value = styleDeclarationValue(named: name, in: declarations) else {
      return nil
    }

    return cssColor(from: value)
  }

  private static func styleDeclarationValue(named name: String, in declarations: [String]) -> String? {
    for declaration in declarations {
      let parts = declaration.split(separator: ":", maxSplits: 1).map(String.init)
      guard parts.count == 2,
        parts[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == name
      else {
        continue
      }

      return parts[1]
    }

    return nil
  }

  private static func cssColor(from value: String) -> NSColor? {
    let cleanedValue = value.replacingOccurrences(
      of: "!important",
      with: "",
      options: .caseInsensitive
    )
    let trimmedValue = cleanedValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedValue.isEmpty else {
      return nil
    }

    if let color = exactCSSColor(from: trimmedValue) {
      return color
    }

    for pattern in [
      "#[0-9a-fA-F]{3,8}\\b",
      "(?i)rgba?\\([^)]*\\)",
      "(?i)hsla?\\([^)]*\\)",
    ] {
      guard let match = firstMatch(in: trimmedValue, pattern: pattern),
        let color = exactCSSColor(from: match)
      else {
        continue
      }

      return color
    }

    for component in trimmedValue.split(whereSeparator: { $0.isWhitespace }) {
      if let color = exactCSSColor(from: String(component)) {
        return color
      }
    }

    return nil
  }

  private static func exactCSSColor(from value: String) -> NSColor? {
    let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowercasedValue = trimmedValue.lowercased()

    guard !["transparent", "inherit", "initial", "unset", "none"].contains(lowercasedValue) else {
      return nil
    }

    if let rgbColor = cssRGBColor(from: lowercasedValue) {
      return rgbColor
    }

    if let color = ColorUtils.stringToColor(trimmedValue) {
      return visibleColor(from: NSColor(color))
    }

    return namedCSSColor(lowercasedValue)
  }

  private static func cssRGBColor(from value: String) -> NSColor? {
    guard value.hasPrefix("rgb(") || value.hasPrefix("rgba("),
      let start = value.firstIndex(of: "("),
      let end = value.lastIndex(of: ")"),
      start < end
    else {
      return nil
    }

    let content = String(value[value.index(after: start)..<end])
      .replacingOccurrences(of: "/", with: " ")
    let tokens = content.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map(String.init)
    guard tokens.count == 3 || tokens.count == 4,
      let red = cssRGBComponent(tokens[0]),
      let green = cssRGBComponent(tokens[1]),
      let blue = cssRGBComponent(tokens[2])
    else {
      return nil
    }

    let alpha = tokens.count == 4 ? (ColorUtils.parseAlphaUnit(tokens[3]) ?? 1) : 1
    return visibleColor(
      from: NSColor(
        deviceRed: CGFloat(red),
        green: CGFloat(green),
        blue: CGFloat(blue),
        alpha: CGFloat(alpha)
      )
    )
  }

  private static func cssRGBComponent(_ token: String) -> Double? {
    let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
    if let percent = ColorUtils.parsePercent(trimmed) {
      return ColorUtils.clampUnit(percent)
    }

    guard let value = Double(trimmed) else {
      return nil
    }

    return ColorUtils.clampUnit(value / 255)
  }

  private static func namedCSSColor(_ value: String) -> NSColor? {
    let colors: [String: NSColor] = [
      "black": .black,
      "white": .white,
      "red": .red,
      "green": .green,
      "blue": .blue,
      "yellow": .yellow,
      "orange": .orange,
      "purple": .purple,
      "brown": .brown,
      "gray": .gray,
      "grey": .gray,
      "cyan": .cyan,
      "magenta": .magenta,
    ]

    guard let color = colors[value] else {
      return nil
    }

    return visibleColor(from: color)
  }

  private static func visibleColor(from color: NSColor) -> NSColor? {
    guard let inspectableColor = ClipRecordRichTextColorMetrics.sRGBColor(from: color),
      inspectableColor.alphaComponent > 0.01
    else {
      return nil
    }

    return color
  }

  private static func firstMatch(in string: String, pattern: String) -> String? {
    guard let expression = try? NSRegularExpression(pattern: pattern) else {
      return nil
    }

    let range = NSRange(string.startIndex..., in: string)
    guard let match = expression.firstMatch(in: string, range: range) else {
      return nil
    }

    let captureRange = match.numberOfRanges > 1 ? match.range(at: 1) : match.range
    guard let range = Range(captureRange, in: string) else {
      return nil
    }

    return String(string[range])
  }

  private static func meaningfulCharacterCount(in string: String) -> Int {
    string.unicodeScalars.reduce(0) { count, scalar in
      CharacterSet.whitespacesAndNewlines.contains(scalar) ? count : count + 1
    }
  }

  private static func meaningfulCharacterCount(in string: String, range: NSRange) -> Int {
    let nsString = string as NSString
    guard range.location != NSNotFound, NSMaxRange(range) <= nsString.length else {
      return 0
    }

    return meaningfulCharacterCount(in: nsString.substring(with: range))
  }

  private static func colorKey(for color: NSColor) -> String {
    guard let color = ClipRecordRichTextColorMetrics.sRGBColor(from: color) else {
      return "\(color)"
    }

    let red = Int(round(color.redComponent * 255))
    let green = Int(round(color.greenComponent * 255))
    let blue = Int(round(color.blueComponent * 255))
    let alpha = Int(round(color.alphaComponent * 255))
    return "\(red)-\(green)-\(blue)-\(alpha)"
  }

  private struct BackgroundCoverage {
    let color: NSColor
    var length: Int
  }

  private struct ElementBackgroundCoverage {
    let color: NSColor
    var length: Int
    let affectsFooterColorScheme: Bool
  }
}

enum ClipRecordRichTextThemeResolver {
  static func contentColorScheme(
    for backgroundColor: NSColor?,
    usesReadabilityBackground: Bool = false
  ) -> ColorScheme? {
    guard let backgroundColor else {
      return nil
    }

    let isDark = ClipRecordRichTextColorMetrics.isDark(backgroundColor)

    if usesReadabilityBackground {
      return isDark ? .dark : .light
    }

    return isDark ? .light : nil
  }

  static func footerColorScheme(for backgroundColor: NSColor?) -> ColorScheme? {
    guard let backgroundColor else {
      return nil
    }

    return ClipRecordRichTextColorMetrics.isDark(backgroundColor) ? .dark : .light
  }
}

enum ClipRecordRichTextDefaultForegroundResolver {
  static func attributedString(
    from attributedString: NSAttributedString,
    usesAdaptiveDefaultForegroundColor: Bool
  ) -> NSAttributedString {
    guard usesAdaptiveDefaultForegroundColor, attributedString.length > 0 else {
      return attributedString
    }

    let mutableString = NSMutableAttributedString(attributedString: attributedString)
    let fullRange = NSRange(location: 0, length: mutableString.length)
    mutableString.enumerateAttribute(.foregroundColor, in: fullRange) { value, range, _ in
      guard value == nil else {
        return
      }

      mutableString.addAttribute(.foregroundColor, value: NSColor.labelColor, range: range)
    }

    return mutableString
  }

  static func cssColor(for colorScheme: ColorScheme?) -> String {
    colorScheme == .dark ? "rgb(255, 255, 255)" : "rgb(0, 0, 0)"
  }
}

enum ClipRecordRichTextTextColorResolver {
  static func hasDeclaredTextColor(in richText: String, format: RichTextFormat) -> Bool {
    switch format {
    case .html:
      return htmlHasDeclaredTextColor(in: richText)
    case .rtf:
      return rtfHasDeclaredTextColor(in: richText)
    }
  }

  private static func htmlHasDeclaredTextColor(in html: String) -> Bool {
    guard let document = try? SwiftSoup.parse(html) else {
      return containsCSSColorDeclaration(in: html)
    }

    if let styledElements = try? document.select("[style]").array() {
      for element in styledElements {
        guard let style = try? element.attr("style") else {
          continue
        }

        if containsCSSColorDeclaration(in: style) {
          return true
        }
      }
    }

    if let colorElements = try? document.select("[color], font[color]").array(),
      !colorElements.isEmpty
    {
      return true
    }

    if let styleElements = try? document.select("style").array() {
      for element in styleElements {
        guard let css = try? element.html() else {
          continue
        }

        if containsCSSColorDeclaration(in: css) {
          return true
        }
      }
    }

    return false
  }

  private static func rtfHasDeclaredTextColor(in rtf: String) -> Bool {
    firstMatch(in: rtf, pattern: #"\\cf[1-9]\d*"#) != nil
  }

  private static func containsCSSColorDeclaration(in css: String) -> Bool {
    firstMatch(in: css, pattern: #"(?is)(^|[;{])\s*color\s*:"#) != nil
  }

  private static func firstMatch(in string: String, pattern: String) -> String? {
    guard let expression = try? NSRegularExpression(pattern: pattern) else {
      return nil
    }

    let range = NSRange(string.startIndex..., in: string)
    guard let match = expression.firstMatch(in: string, range: range),
      let matchRange = Range(match.range, in: string)
    else {
      return nil
    }

    return String(string[matchRange])
  }
}

enum ClipRecordRichTextReadabilityResolver {
  private static let fallbackLightBackground = NSColor(
    srgbRed: 0.97,
    green: 0.97,
    blue: 0.97,
    alpha: 1
  )
  private static let fallbackDarkBackground = NSColor(
    srgbRed: 0.08,
    green: 0.08,
    blue: 0.08,
    alpha: 1
  )
  private static let defaultForegroundColor = NSColor(
    srgbRed: 0,
    green: 0,
    blue: 0,
    alpha: 1
  )

  static func backgroundColor(
    for attributedString: NSAttributedString,
    usesDefaultForegroundColorWhenMissing: Bool = false
  ) -> NSColor? {
    let foregroundColors = resolvedForegroundColorCoverages(
      in: attributedString,
      usesDefaultForegroundColorWhenMissing: usesDefaultForegroundColorWhenMissing
    )
    guard !foregroundColors.isEmpty else {
      return nil
    }

    let lightScore = contrastScore(
      for: foregroundColors,
      backgroundColor: fallbackLightBackground
    )
    let darkScore = contrastScore(
      for: foregroundColors,
      backgroundColor: fallbackDarkBackground
    )

    return darkScore > lightScore ? fallbackDarkBackground : fallbackLightBackground
  }

  static func hasForegroundColor(in attributedString: NSAttributedString) -> Bool {
    !foregroundColorCoverages(in: attributedString).isEmpty
  }

  private static func resolvedForegroundColorCoverages(
    in attributedString: NSAttributedString,
    usesDefaultForegroundColorWhenMissing: Bool
  ) -> [ForegroundColorCoverage] {
    let foregroundColors = foregroundColorCoverages(in: attributedString)
    guard usesDefaultForegroundColorWhenMissing,
      foregroundColors.isEmpty,
      let defaultForegroundCoverage = defaultForegroundColorCoverage(in: attributedString)
    else {
      return foregroundColors
    }

    return [defaultForegroundCoverage]
  }

  private static func foregroundColorCoverages(
    in attributedString: NSAttributedString
  ) -> [ForegroundColorCoverage] {
    let string = attributedString.string
    let fullRange = NSRange(location: 0, length: attributedString.length)
    var coverages: [ForegroundColorCoverage] = []

    attributedString.enumerateAttribute(.foregroundColor, in: fullRange) { value, range, _ in
      guard let color = value as? NSColor,
        let sRGBColor = ClipRecordRichTextColorMetrics.sRGBColor(from: color),
        sRGBColor.alphaComponent > 0.05
      else {
        return
      }

      let length = meaningfulCharacterCount(in: string, range: range)
      guard length > 0 else {
        return
      }

      coverages.append(ForegroundColorCoverage(color: sRGBColor, length: length))
    }

    return coverages
  }

  private static func defaultForegroundColorCoverage(
    in attributedString: NSAttributedString
  ) -> ForegroundColorCoverage? {
    let length = meaningfulCharacterCount(in: attributedString.string)
    guard length > 0 else {
      return nil
    }

    return ForegroundColorCoverage(color: defaultForegroundColor, length: length)
  }

  private static func contrastScore(
    for foregroundColors: [ForegroundColorCoverage],
    backgroundColor: NSColor
  ) -> CGFloat {
    let totalLength = foregroundColors.reduce(0) { $0 + $1.length }
    guard totalLength > 0 else {
      return 0
    }

    return foregroundColors.reduce(0) { partialResult, coverage in
      let contrast = ClipRecordRichTextColorMetrics.contrastRatio(
        foregroundColor: coverage.color,
        backgroundColor: backgroundColor
      )
      return partialResult + contrast * CGFloat(coverage.length)
    } / CGFloat(totalLength)
  }

  private static func meaningfulCharacterCount(in string: String) -> Int {
    string.unicodeScalars.filter {
      !CharacterSet.whitespacesAndNewlines.contains($0)
    }.count
  }

  private static func meaningfulCharacterCount(in string: String, range: NSRange) -> Int {
    guard let swiftRange = Range(range, in: string) else {
      return 0
    }

    return string[swiftRange].unicodeScalars.filter {
      !CharacterSet.whitespacesAndNewlines.contains($0)
    }.count
  }

  private struct ForegroundColorCoverage {
    let color: NSColor
    let length: Int
  }
}

enum ClipRecordRichTextColorMetrics {
  static func isDark(_ color: NSColor) -> Bool {
    guard let sRGBColor = sRGBColor(from: color) else {
      return false
    }

    return relativeLuminance(of: sRGBColor) < 0.5
  }

  static func contrastRatio(foregroundColor: NSColor, backgroundColor: NSColor) -> CGFloat {
    guard let compositedForegroundColor = compositedColor(foregroundColor, over: backgroundColor),
      let sRGBBackgroundColor = sRGBColor(from: backgroundColor)
    else {
      return 0
    }

    let foregroundLuminance = relativeLuminance(of: compositedForegroundColor)
    let backgroundLuminance = relativeLuminance(of: sRGBBackgroundColor)
    let lighterLuminance = max(foregroundLuminance, backgroundLuminance)
    let darkerLuminance = min(foregroundLuminance, backgroundLuminance)
    return (lighterLuminance + 0.05) / (darkerLuminance + 0.05)
  }

  static func sRGBColor(from color: NSColor) -> NSColor? {
    color.usingColorSpace(.sRGB)
      ?? color.usingColorSpace(.deviceRGB)
      ?? color.usingColorSpace(.genericRGB)
  }

  private static func compositedColor(_ foregroundColor: NSColor, over backgroundColor: NSColor)
    -> NSColor?
  {
    guard let foregroundColor = sRGBColor(from: foregroundColor),
      let backgroundColor = sRGBColor(from: backgroundColor)
    else {
      return nil
    }

    let alpha = foregroundColor.alphaComponent
    let red = foregroundColor.redComponent * alpha + backgroundColor.redComponent * (1 - alpha)
    let green = foregroundColor.greenComponent * alpha + backgroundColor.greenComponent * (1 - alpha)
    let blue = foregroundColor.blueComponent * alpha + backgroundColor.blueComponent * (1 - alpha)

    return NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
  }

  private static func relativeLuminance(of color: NSColor) -> CGFloat {
    let red = linearComponent(color.redComponent)
    let green = linearComponent(color.greenComponent)
    let blue = linearComponent(color.blueComponent)
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue
  }

  private static func linearComponent(_ component: CGFloat) -> CGFloat {
    if component <= 0.03928 {
      return component / 12.92
    }

    return pow((component + 0.055) / 1.055, 2.4)
  }
}

enum ClipRecordDetailFooterFormatter {
  static func textInfo(for text: String) -> [String] {
    let normalizedText = text.replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")
    let characterCount = normalizedText.count
    let wordCount = normalizedText.split(whereSeparator: \.isWhitespace).count
    let lineCount = normalizedText.isEmpty
      ? 0
      : normalizedText.split(separator: "\n", omittingEmptySubsequences: false).count

    return [
      localizedCount(
        characterCount,
        oneKey: "card.detail.character_count.one",
        otherKey: "card.detail.character_count.other"
      ),
      localizedCount(
        wordCount,
        oneKey: "card.detail.word_count.one",
        otherKey: "card.detail.word_count.other"
      ),
      localizedCount(
        lineCount,
        oneKey: "card.detail.line_count.one",
        otherKey: "card.detail.line_count.other"
      ),
    ]
  }

  static func linkInfo(for text: String?) -> [String] {
    [text ?? ""]
  }

  static func imageFormat(for record: ClipRecord) -> String? {
    if let imageFormat = record.imageFormat {
      return imageFormat.rawValue.uppercased()
    }

    if let imageFilePath = record.imageFilePath {
      let fileExtension = FileUtils.fileExtension(
        of: FileUtils.normalizedFileURL(fromPath: imageFilePath)
      )
      if !fileExtension.isEmpty {
        return fileExtension.uppercased()
      }
    }

    return nil
  }

  static func filesInfo(for files: [FileRecord]) -> [String] {
    let sortedFiles = files.sorted { $0.createdAt < $1.createdAt }

    if sortedFiles.count == 1, let file = sortedFiles.first {
      return [
        file.path,
        DataSizeUtils.formatBytesToReadableSize(file.size),
      ]
    }

    let totalSize = sortedFiles.reduce(Int64(0)) { $0 + $1.size }
    return [
      localizedCount(
        sortedFiles.count,
        oneKey: "card.detail.file_count.one",
        otherKey: "card.detail.file_count.other"
      ),
      DataSizeUtils.formatBytesToReadableSize(totalSize),
    ]
  }

  static func imageInfo(for record: ClipRecord) -> [[String]] {
    let format = imageFormat(for: record) ?? L10n.shared["card.title_image"]
    let resolution = resolution(width: record.imageWidth, height: record.imageHeight)

    guard let url = ClipRecordDetailImageSource.originalFileURL(for: record) else {
      return [[format, resolution]]
    }

    return [
      [format, resolution],
      [url.path],
    ]
  }

  static func videoInfo(
    for record: ClipRecord,
    metadata: VideoFileMetadata?
  ) -> [[String]] {
    guard let file = record.files?.first else {
      return [[L10n.shared["card.no_files"]]]
    }

    let fallbackFormat = FileUtils.fileExtension(
      of: FileUtils.normalizedFileURL(fromPath: file.path)
    )
    .uppercased()
    let fileSizeText = DataSizeUtils.formatBytesToReadableSize(file.size)
    let durationText = VideoDurationFormatter.string(from: metadata?.duration)

    var items = [
      metadata?.format ?? (fallbackFormat.isEmpty ? L10n.shared["card.title_video"] : fallbackFormat),
      durationText,
    ]

    if let dimensions = metadata?.dimensions {
      items.append(dimensions)
    }

    if let frameRate = metadata?.frameRate {
      items.append(frameRate)
    }

    if let codec = metadata?.codec {
      items.append(codec)
    }

    items.append(fileSizeText)
    return [items, [file.path]]
  }

  static func colorInfo(for record: ClipRecord) -> [String] {
    let displayValue = colorDisplayValue(for: record)
    let format = record.colorFormat?.detailDisplayName
      ?? ColorUtils.getColorFormat(displayValue)
      ?? ColorUtils.getColorFormat(record.color ?? "")
      ?? L10n.shared["card.detail.format"]

    return displayValue.isEmpty ? [format] : [format, displayValue]
  }

  private static func resolution(width: Int?, height: Int?) -> String {
    guard let width, let height, width > 0, height > 0 else {
      return L10n.shared["card.detail.unknown"]
    }

    return "\(width)x\(height)"
  }

  private static func colorDisplayValue(for record: ClipRecord) -> String {
    for value in [record.text, record.color] {
      let trimmedValue = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if !trimmedValue.isEmpty {
        return trimmedValue
      }
    }

    return ""
  }

  private static func localizedCount(_ count: Int, oneKey: String, otherKey: String) -> String {
    let key = count == 1 ? oneKey : otherKey
    return String.localizedStringWithFormat(L10n.shared[key], count)
  }
}

private extension ColorFormat {
  var detailDisplayName: String {
    switch self {
    case .hex:
      return "HEX"
    case .rgb:
      return "RGB"
    case .hsl:
      return "HSL"
    case .hwb:
      return "HWB"
    case .cmyk:
      return "CMYK"
    case .lab:
      return "Lab"
    case .lch:
      return "LCH"
    case .oklab:
      return "OKLab"
    case .oklch:
      return "OKLCH"
    }
  }
}

// MARK: - 外部资源辅助

struct ClipRecordDetailFileReference {
  let path: String
  let securityScopedBookmarkData: Data?

  init(path: String, securityScopedBookmarkData: Data?) {
    self.path = FileUtils.normalizedFileURL(fromPath: path).path
    self.securityScopedBookmarkData = securityScopedBookmarkData
  }

  init(file: FileRecord) {
    self.init(path: file.path, securityScopedBookmarkData: file.securityScopedBookmarkData)
  }

  var normalizedURL: URL {
    FileUtils.normalizedFileURL(fromPath: path)
  }
}

enum ClipRecordDetailURLResolver {
  static func webURL(from text: String?) -> URL? {
    guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines),
      !text.isEmpty
    else {
      return nil
    }

    if let url = URL(string: text), url.scheme != nil {
      return url
    }

    return URL(string: "https://\(text)")
  }
}

enum ClipRecordDetailImageSource {
  static func originalFileReference(for record: ClipRecord) -> ClipRecordDetailFileReference? {
    guard let imageFilePath = record.imageFilePath else {
      return nil
    }

    let url = FileUtils.normalizedFileURL(fromPath: imageFilePath)
    guard !isAppManagedImageURL(url) else {
      return nil
    }

    return ClipRecordDetailFileReference(
      path: url.path,
      securityScopedBookmarkData: record.imageSecurityScopedBookmarkData
    )
  }

  static func originalFileURL(for record: ClipRecord) -> URL? {
    originalFileReference(for: record)?.normalizedURL
  }

  private static func isAppManagedImageURL(_ url: URL) -> Bool {
    let storageURL = Constants.appSupportURL
      .appendingPathComponent("PasteboardImages")
      .standardizedFileURL
      .resolvingSymlinksInPath()
    let storagePath = storageURL.path

    return url.path == storagePath || url.path.hasPrefix("\(storagePath)/")
  }
}

enum ClipRecordDetailImageLoader {
  private static let logger = Logger(label: "kumu.clip-record-detail-image-loader")

  static func fullResolutionImage(for record: ClipRecord) -> NSImage? {
    guard let imageFilePath = record.imageFilePath, !imageFilePath.isEmpty else {
      logger.error("❌ 图片详情缺少原图路径: recordID=\(record.id.uuidString)")
      return nil
    }

    let access = ClipRecordFileAccess.scopedURL(
      path: imageFilePath,
      bookmarkData: record.imageSecurityScopedBookmarkData,
      purpose: "image-detail-original"
    )
    defer { access.stopAccessing() }

    let url = access.url
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
      !isDirectory.boolValue
    else {
      logger.error(
        "❌ 图片详情原图文件不存在或不是普通文件: recordID=\(record.id.uuidString), path=\(url.path), hasBookmark=\(record.imageSecurityScopedBookmarkData != nil), usedBookmark=\(access.usedBookmark), securityScoped=\(access.isAccessingSecurityScopedResource)"
      )
      return nil
    }

    guard let image = NSImage(contentsOfFile: url.path) else {
      logger.error(
        "❌ 图片详情原图解码失败: recordID=\(record.id.uuidString), path=\(url.path), hasBookmark=\(record.imageSecurityScopedBookmarkData != nil), usedBookmark=\(access.usedBookmark), securityScoped=\(access.isAccessingSecurityScopedResource)"
      )
      return nil
    }

    let sizeText =
      (try? FileUtils.fileSizeBytes(at: url)).map(DataSizeUtils.formatBytesToReadableSize)
      ?? "unknown"
    logger.debug(
      "🖼️ 图片详情原图读取成功: recordID=\(record.id.uuidString), path=\(url.path), fileSize=\(sizeText), imageSize=\(Int(image.size.width))x\(Int(image.size.height)), hasBookmark=\(record.imageSecurityScopedBookmarkData != nil), usedBookmark=\(access.usedBookmark), securityScoped=\(access.isAccessingSecurityScopedResource)"
    )
    return image
  }
}

enum ClipRecordDetailWorkspace {
  private static let logger = Logger(label: Constants.loggerLabel("clip-record-detail-workspace"))
  private static let finderBundleIdentifier = "com.apple.finder"

  static func open(_ url: URL) {
    guard NSWorkspace.shared.open(url) else {
      logger.warning("⚠️ 无法打开外部资源: path=\(url.path)")
      return
    }
  }

  static func open(_ fileReference: ClipRecordDetailFileReference) {
    let access = ClipRecordFileAccess.scopedURL(
      path: fileReference.path,
      bookmarkData: fileReference.securityScopedBookmarkData,
      purpose: "detail-open"
    )
    defer { access.stopAccessing() }

    open(access.url)
  }

  @discardableResult
  static func reveal(_ urls: [URL]) -> Bool {
    let existingURLs = urls.filter { url in
      FileManager.default.fileExists(atPath: url.path)
    }
    guard !existingURLs.isEmpty else {
      logger.warning("⚠️ Finder 显示失败，文件不存在或不可访问")
      return false
    }

    NSWorkspace.shared.activateFileViewerSelecting(existingURLs)
    requestFinderForeground()
    return true
  }

  private static func requestFinderForeground() {
    Task { @MainActor in
      await Task.yield()
      activateFinder()

      // Finder 可能会先处理文件选中，再创建或抬起窗口；延迟补一次激活可避免时序竞争。
      try? await Task.sleep(for: .milliseconds(250))
      activateFinder()
    }
  }

  @MainActor
  private static func activateFinder() {
    let activationOptions: NSApplication.ActivationOptions = [
      .activateAllWindows,
    ]

    _ = NSRunningApplication
      .runningApplications(withBundleIdentifier: finderBundleIdentifier)
      .first?
      .activate(options: activationOptions)

    guard let finderURL = NSWorkspace.shared.urlForApplication(
      withBundleIdentifier: finderBundleIdentifier
    ) else {
      logger.warning("⚠️ 无法定位 Finder.app")
      return
    }

    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = true
    NSWorkspace.shared.openApplication(
      at: finderURL,
      configuration: configuration
    ) { application, error in
      if let error {
        logger.warning("⚠️ Finder 激活失败: \(error.localizedDescription)")
        return
      }

      application?.activate(options: activationOptions)
    }
  }

  @discardableResult
  static func reveal(_ fileReferences: [ClipRecordDetailFileReference]) -> Bool {
    let accesses = fileReferences.map {
      ClipRecordFileAccess.scopedURL(
        path: $0.path,
        bookmarkData: $0.securityScopedBookmarkData,
        purpose: "detail-reveal"
      )
    }
    defer {
      for access in accesses {
        access.stopAccessing()
      }
    }

    return reveal(accesses.map(\.url))
  }

  static func defaultAppName(
    for url: URL,
    fallback: String = L10n.shared["card.detail.default_app"]
  ) -> String {
    guard let appURL = NSWorkspace.shared.urlForApplication(toOpen: url) else {
      return fallback
    }

    if let bundle = Bundle(url: appURL),
      let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String,
      !displayName.isEmpty
    {
      return displayName
    }

    let displayName = FileManager.default.displayName(atPath: appURL.path)
    return displayName.replacingOccurrences(of: ".app", with: "")
  }
}
