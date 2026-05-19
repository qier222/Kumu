import AppKit
import Defaults
import SwiftUI

struct RichTextCardView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject private var l10n = L10n.shared
  @Default(.improveListScrollingPerformance) private var improveListScrollingPerformance: Bool
  let clipRecord: ClipRecord

  var body: some View {
    let payload = RichTextCardPayloadResolver.payload(for: clipRecord)

    switch CardContentPresentation.presentation(
      improvesListScrollingPerformance: improveListScrollingPerformance
    ) {
    case .fixed:
      fixedCard(payload)
    case .scrollEdgeFade:
      scrollEdgeFadeCard(payload)
    }
  }

  private func fixedCard(_ payload: RichTextCardPayload?) -> some View {
    ZStack(alignment: .bottomLeading) {
      clippedFixedContent(payload)

      bottomView
    }
    .allowsHitTesting(false)
  }

  private func clippedFixedContent(_ payload: RichTextCardPayload?) -> some View {
    return cardContent(payload, presentation: .fixed)
      .frame(
        width: UISizes.CardSize.width,
        height: CardPreviewLayout.contentHeight,
        alignment: .topLeading
      )
      .clipped()
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private func scrollEdgeFadeCard(_ payload: RichTextCardPayload?) -> some View {
    ScrollView {
      cardContent(payload, presentation: .scrollEdgeFade)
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
    .scrollEdgeEffectHidden(false, for: .all)
    .safeAreaBar(
      edge: .bottom,
      content: {
        themedBottomView(for: payload)
      }
    )
  }

  @ViewBuilder
  private func themedBottomView(for payload: RichTextCardPayload?) -> some View {
    if let payload {
      bottomView
        .modifier(RichTextCardInternalThemeModifier(colorScheme: payload.footerColorScheme))
    } else {
      bottomView
    }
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

  private func richTextContent(
    _ payload: RichTextCardPayload,
    presentation: CardContentPresentation
  ) -> some View {
    RichTextCardAttributedTextView(
      attributedString: payload.attributedString,
      backgroundColor: payload.backgroundColor,
      colorScheme: effectiveColorScheme(for: payload),
      textContainerInset: RichTextCardLayout.textContainerInset,
      minimumHeight: RichTextCardLayout.minimumTextHeight(for: presentation)
    )
    .frame(width: UISizes.CardSize.width, alignment: .topLeading)
    .frame(
      minHeight: RichTextCardLayout.minimumTextHeight(for: presentation),
      alignment: .topLeading
    )
    .allowsHitTesting(false)
  }

  @ViewBuilder
  private func cardContent(
    _ payload: RichTextCardPayload?,
    presentation: CardContentPresentation
  ) -> some View {
    if let payload {
      richTextContent(payload, presentation: presentation)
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

  private func effectiveColorScheme(for payload: RichTextCardPayload) -> ColorScheme? {
    payload.internalColorScheme
      ?? (payload.usesAdaptiveDefaultForegroundColor ? colorScheme : nil)
  }
}

private enum RichTextCardLayout {
  static let previewLineLimit = 15
  static let textContainerInset = NSSize(width: 10, height: 10)

  static func minimumTextHeight(for presentation: CardContentPresentation) -> CGFloat {
    switch presentation {
    case .fixed:
      return CardPreviewLayout.contentHeight
    case .scrollEdgeFade:
      return UISizes.CardSize.height
    }
  }
}

private final class RichTextCardNSTextView: NSTextView {
  var minimumRenderedHeight: CGFloat = 0 {
    didSet {
      invalidateIntrinsicContentSize()
    }
  }

  override var intrinsicContentSize: NSSize {
    guard let layoutManager, let textContainer else {
      return NSSize(width: NSView.noIntrinsicMetric, height: minimumRenderedHeight)
    }

    layoutManager.ensureLayout(for: textContainer)
    let textHeight =
      layoutManager.usedRect(for: textContainer).height + textContainerInset.height * 2
    return NSSize(
      width: NSView.noIntrinsicMetric,
      height: max(ceil(textHeight), minimumRenderedHeight)
    )
  }
}

private struct RichTextCardAttributedTextView: NSViewRepresentable {
  let attributedString: NSAttributedString
  let backgroundColor: NSColor?
  let colorScheme: ColorScheme?
  let textContainerInset: NSSize
  let minimumHeight: CGFloat

  func makeNSView(context: Context) -> RichTextCardNSTextView {
    let textView = RichTextCardNSTextView()
    textView.minimumRenderedHeight = minimumHeight
    textView.minSize = NSSize(width: 0, height: minimumHeight)
    textView.maxSize = NSSize(
      width: CGFloat.greatestFiniteMagnitude,
      height: CGFloat.greatestFiniteMagnitude
    )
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

  func updateNSView(_ textView: RichTextCardNSTextView, context: Context) {
    updateTextView(textView)
  }

  private func updateTextView(_ textView: RichTextCardNSTextView) {
    textView.minimumRenderedHeight = minimumHeight
    textView.minSize = NSSize(width: 0, height: minimumHeight)
    textView.textStorage?.setAttributedString(attributedString)
    textView.textContainerInset = textContainerInset
    textView.drawsBackground = backgroundColor != nil
    textView.backgroundColor = backgroundColor ?? .clear
    textView.appearance = colorScheme.flatMap { scheme in
      NSAppearance(named: scheme == .light ? .aqua : .darkAqua)
    }
    textView.textContainer?.containerSize = NSSize(
      width: textContainerWidth(for: textView),
      height: CGFloat.greatestFiniteMagnitude
    )
    textView.invalidateIntrinsicContentSize()
    resetVisiblePosition(of: textView)
  }

  private func textContainerWidth(for textView: NSTextView) -> CGFloat {
    let availableWidth = textView.bounds.width - textContainerInset.width * 2
    if availableWidth > 0 {
      return availableWidth
    }

    return max(UISizes.CardSize.width - textContainerInset.width * 2, 0)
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
      let resolvedAttributedString = ClipRecordRichTextAttributedStringResolver.attributedString(
        from: richText,
        format: format
      )
    else {
      return nil
    }

    let convertedAttributedString = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: resolvedAttributedString.value,
      richText: richText,
      format: format,
      isMonospaced: MonospacedApps.isMonospaced(bundleId: record.sourceAppBundleId ?? "")
    )
    let previewAttributedString = RichTextCardLineLimiter.attributedString(
      from: convertedAttributedString,
      lineLimit: RichTextCardLayout.previewLineLimit
    )
    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: previewAttributedString,
      richText: richText,
      format: format,
      documentAttributes: resolvedAttributedString.documentAttributes
    )
    let background = style.background
    let backgroundColor = background?.color

    return RichTextCardPayload(
      attributedString: ClipRecordRichTextDefaultForegroundResolver.attributedString(
        from: previewAttributedString,
        usesAdaptiveDefaultForegroundColor: style.usesAdaptiveDefaultForegroundColor
      ),
      backgroundColor: backgroundColor,
      internalColorScheme: ClipRecordRichTextThemeResolver.contentColorScheme(
        for: backgroundColor,
        usesReadabilityBackground: background?.usesReadabilityBackground == true
      ),
      footerColorScheme: background?.affectsFooterColorScheme == true
        ? ClipRecordRichTextThemeResolver.footerColorScheme(for: backgroundColor)
        : nil,
      usesAdaptiveDefaultForegroundColor: style.usesAdaptiveDefaultForegroundColor
    )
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

private struct RichTextCardPayload {
  let attributedString: NSAttributedString
  let backgroundColor: NSColor?
  let internalColorScheme: ColorScheme?
  let footerColorScheme: ColorScheme?
  let usesAdaptiveDefaultForegroundColor: Bool
}
