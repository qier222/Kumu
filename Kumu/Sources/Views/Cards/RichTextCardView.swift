import AppKit
import SwiftUI

struct RichTextCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord

  var body: some View {
    let payload = RichTextCardPayloadResolver.payload(for: clipRecord)

    ScrollView {
      cardContent(payload)
    }
    .background(
      backgroundFill(for: payload?.backgroundColor)
        .ignoresSafeArea(.container, edges: .bottom)
    )
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
      RichTextCardScrollPosition.resetToTop(scrollView)
    }
    .allowsHitTesting(false)
    .scrollEdgeEffectStyle(.soft, for: .bottom)
    .safeAreaBar(
      edge: .bottom,
      content: {
        if let payload {
          bottomView
            .modifier(RichTextCardInternalThemeModifier(colorScheme: payload.footerColorScheme))
        } else {
          bottomView
        }
      }
    )
  }

  private var bottomView: some View {
    let extraInfo = String(
      format: l10n["card.info_characters"], clipRecord.textCount ?? 0)
    return CardBottomView(
      clipRecord: clipRecord,
      title: l10n["card.title_rich_text"],
      extraInfo: extraInfo
    )
  }

  private func richTextContent(_ payload: RichTextCardPayload) -> some View {
    RichTextCardAttributedTextView(
      attributedString: payload.attributedString,
      backgroundColor: payload.backgroundColor,
      colorScheme: payload.internalColorScheme,
      textContainerInset: RichTextCardLayout.textContainerInset
    )
    .frame(
      width: UISizes.CardSize.width,
      height: UISizes.CardSize.height,
      alignment: .topLeading
    )
    .allowsHitTesting(false)
  }

  @ViewBuilder
  private func cardContent(_ payload: RichTextCardPayload?) -> some View {
    if let payload {
      richTextContent(payload)
    } else {
      plainTextContent
    }
  }

  private var plainTextContent: some View {
    VStack(alignment: .leading) {
      Text(displayText)
        .font(.body)
        .foregroundColor(.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .monospaced(MonospacedApps.isMonospaced(bundleId: clipRecord.sourceAppBundleId ?? ""))
    }
    .padding([.top, .horizontal], 10)
  }

  private var displayText: String {
    let text = clipRecord.text ?? clipRecord.richText ?? ""
    let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(
      of: "\r", with: "\n")
    let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    return lines.prefix(RichTextCardLayout.previewLineLimit).joined(separator: "\n")
  }

  private func backgroundFill(for color: NSColor?) -> Color {
    color.map { Color(nsColor: $0) } ?? Color.clear
  }
}

private enum RichTextCardLayout {
  static let previewLineLimit = 15
  static let textContainerInset = NSSize(width: 10, height: 10)
}

private struct RichTextCardAttributedTextView: NSViewRepresentable {
  let attributedString: NSAttributedString
  let backgroundColor: NSColor?
  let colorScheme: ColorScheme?
  let textContainerInset: NSSize

  func makeNSView(context: Context) -> NSTextView {
    let textView = NSTextView()
    textView.isEditable = false
    textView.isSelectable = false
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.autoresizingMask = [.width, .height]
    textView.textContainer?.lineFragmentPadding = 0
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.heightTracksTextView = false

    updateTextView(textView)
    return textView
  }

  func updateNSView(_ textView: NSTextView, context: Context) {
    updateTextView(textView)
  }

  private func updateTextView(_ textView: NSTextView) {
    textView.textStorage?.setAttributedString(attributedString)
    textView.textContainerInset = textContainerInset
    textView.drawsBackground = backgroundColor != nil
    textView.backgroundColor = backgroundColor ?? .clear
    textView.appearance = colorScheme.flatMap { scheme in
      NSAppearance(named: scheme == .light ? .aqua : .darkAqua)
    }
    textView.textContainer?.containerSize = NSSize(
      width: max(textView.bounds.width, UISizes.CardSize.width),
      height: CGFloat.greatestFiniteMagnitude
    )
    resetVisiblePosition(of: textView)
  }

  private func resetVisiblePosition(of textView: NSTextView) {
    textView.setSelectedRange(NSRange(location: 0, length: 0))

    if let textContainer = textView.textContainer {
      textView.layoutManager?.ensureLayout(for: textContainer)
    }

    textView.scrollRangeToVisible(NSRange(location: 0, length: 0))
    textView.setBoundsOrigin(.zero)
  }
}

private enum RichTextCardScrollPosition {
  static func resetToTop(_ scrollView: NSScrollView) {
    applyReset(to: scrollView)

    Task { @MainActor in
      applyReset(to: scrollView)
    }
  }

  private static func applyReset(to scrollView: NSScrollView) {
    guard let documentView = scrollView.documentView else {
      return
    }

    let targetY: CGFloat =
      documentView.isFlipped
      ? 0
      : max(documentView.bounds.height - scrollView.contentView.bounds.height, 0)
    scrollView.contentView.scroll(to: NSPoint(x: 0, y: targetY))
    scrollView.reflectScrolledClipView(scrollView.contentView)
  }
}

private struct RichTextCardInternalThemeModifier: ViewModifier {
  let colorScheme: ColorScheme?

  @ViewBuilder
  func body(content: Content) -> some View {
    if let colorScheme {
      content.environment(\.colorScheme, colorScheme)
    } else {
      content
    }
  }
}

private enum RichTextCardPayloadResolver {
  static func payload(for record: ClipRecord) -> RichTextCardPayload? {
    guard let richText = record.richText,
      let format = record.richTextFormat,
      let attributedString = attributedString(from: richText, format: format)
    else {
      return nil
    }

    let convertedAttributedString = ClipRecordRichTextFontResolver.systemFontAttributedString(
      from: attributedString.value,
      isMonospaced: MonospacedApps.isMonospaced(bundleId: record.sourceAppBundleId ?? "")
    )
    let previewAttributedString = RichTextCardLineLimiter.attributedString(
      from: convertedAttributedString,
      lineLimit: RichTextCardLayout.previewLineLimit
    )
    let explicitBackgroundColor = backgroundColor(
      for: previewAttributedString,
      richText: richText,
      format: format,
      documentAttributes: attributedString.documentAttributes
    )
    let readabilityBackgroundColor =
      explicitBackgroundColor == nil
      ? RichTextCardReadabilityResolver.backgroundColor(for: previewAttributedString)
      : nil
    let backgroundColor = explicitBackgroundColor ?? readabilityBackgroundColor

    return RichTextCardPayload(
      attributedString: previewAttributedString,
      backgroundColor: backgroundColor,
      internalColorScheme: RichTextCardThemeResolver.contentColorScheme(
        for: backgroundColor,
        usesReadabilityBackground: readabilityBackgroundColor != nil
      ),
      footerColorScheme: RichTextCardThemeResolver.footerColorScheme(for: backgroundColor)
    )
  }

  private static func attributedString(
    from richText: String,
    format: RichTextFormat
  ) -> ResolvedAttributedString? {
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

    return ResolvedAttributedString(
      value: attributedString,
      documentAttributes: documentAttributes as? [NSAttributedString.DocumentAttributeKey: Any]
    )
  }

  private static func backgroundColor(
    for attributedString: NSAttributedString,
    richText: String,
    format: RichTextFormat,
    documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]?
  ) -> NSColor? {
    switch format {
    case .rtf:
      return ClipRecordRichTextBackgroundResolver.backgroundColor(
        in: attributedString,
        documentAttributes: documentAttributes
      )
    case .html:
      return ClipRecordRichTextBackgroundResolver.backgroundColor(
        for: richText,
        format: format
      )
        ?? ClipRecordRichTextBackgroundResolver.backgroundColor(
          in: attributedString,
          documentAttributes: documentAttributes
        )
    }
  }

  private struct ResolvedAttributedString {
    let value: NSAttributedString
    let documentAttributes: [NSAttributedString.DocumentAttributeKey: Any]?
  }
}

private enum RichTextCardLineLimiter {
  static func attributedString(
    from attributedString: NSAttributedString,
    lineLimit: Int
  ) -> NSAttributedString {
    guard lineLimit > 0 else {
      return NSAttributedString()
    }

    let endIndex = endIndex(forFirstLineCount: lineLimit, in: attributedString.string)
    guard endIndex < attributedString.length else {
      return attributedString
    }

    return attributedString.attributedSubstring(from: NSRange(location: 0, length: endIndex))
  }

  private static func endIndex(forFirstLineCount lineLimit: Int, in string: String) -> Int {
    let nsString = string as NSString
    var currentLine = 1
    var index = 0

    while index < nsString.length {
      let character = nsString.character(at: index)
      if isLineBreak(character) {
        if currentLine == lineLimit {
          return index
        }

        currentLine += 1
        if character == 13,
          index + 1 < nsString.length,
          nsString.character(at: index + 1) == 10
        {
          index += 1
        }
      }

      index += 1
    }

    return nsString.length
  }

  private static func isLineBreak(_ character: unichar) -> Bool {
    character == 10 || character == 13
  }
}

private enum RichTextCardThemeResolver {
  static func contentColorScheme(
    for backgroundColor: NSColor?,
    usesReadabilityBackground: Bool = false
  ) -> ColorScheme? {
    guard let backgroundColor else {
      return nil
    }

    let isDark = RichTextCardColorMetrics.isDark(backgroundColor)

    if usesReadabilityBackground {
      return isDark ? .dark : .light
    }

    return isDark ? .light : nil
  }

  static func footerColorScheme(for backgroundColor: NSColor?) -> ColorScheme? {
    guard let backgroundColor else {
      return nil
    }

    return RichTextCardColorMetrics.isDark(backgroundColor) ? .dark : .light
  }
}

private enum RichTextCardReadabilityResolver {
  private static let fallbackLightBackground = NSColor(calibratedWhite: 0.97, alpha: 1)
  private static let fallbackDarkBackground = NSColor(calibratedWhite: 0.08, alpha: 1)

  static func backgroundColor(for attributedString: NSAttributedString) -> NSColor? {
    let foregroundColors = foregroundColorCoverages(in: attributedString)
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

  private static func foregroundColorCoverages(
    in attributedString: NSAttributedString
  ) -> [ForegroundColorCoverage] {
    let string = attributedString.string
    let fullRange = NSRange(location: 0, length: attributedString.length)
    var coverages: [ForegroundColorCoverage] = []

    attributedString.enumerateAttribute(.foregroundColor, in: fullRange) { value, range, _ in
      guard let color = value as? NSColor,
        let sRGBColor = RichTextCardColorMetrics.sRGBColor(from: color),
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

  private static func contrastScore(
    for foregroundColors: [ForegroundColorCoverage],
    backgroundColor: NSColor
  ) -> CGFloat {
    let totalLength = foregroundColors.reduce(0) { $0 + $1.length }
    guard totalLength > 0 else {
      return 0
    }

    return foregroundColors.reduce(0) { partialResult, coverage in
      let contrast = RichTextCardColorMetrics.contrastRatio(
        foregroundColor: coverage.color,
        backgroundColor: backgroundColor
      )
      return partialResult + contrast * CGFloat(coverage.length)
    } / CGFloat(totalLength)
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

private enum RichTextCardColorMetrics {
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

private struct RichTextCardPayload {
  let attributedString: NSAttributedString
  let backgroundColor: NSColor?
  let internalColorScheme: ColorScheme?
  let footerColorScheme: ColorScheme?
}
