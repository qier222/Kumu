import AppKit
import SwiftUI

enum RichTextCardRenderingPolicy {
  static let rendersListCardsAsPlainText = false
}

struct RichTextCardView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord

  var body: some View {
    let payload =
      RichTextCardRenderingPolicy.rendersListCardsAsPlainText
      ? nil
      : RichTextCardPayloadResolver.payload(for: clipRecord)
    fixedCard(payload)
  }

  private func fixedCard(_ payload: RichTextCardPayload?) -> some View {
    ZStack(alignment: .bottomLeading) {
      clippedFixedContent(payload)

      bottomView
    }
    .allowsHitTesting(false)
  }

  private func clippedFixedContent(_ payload: RichTextCardPayload?) -> some View {
    return cardContent(payload)
      .frame(
        width: UISizes.CardSize.width,
        height: CardPreviewLayout.contentHeight,
        alignment: .topLeading
      )
      .clipped()
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
      colorScheme: effectiveColorScheme(for: payload),
      textContainerInset: RichTextCardLayout.textContainerInset,
      minimumHeight: RichTextCardLayout.minimumTextHeight
    )
    .frame(width: UISizes.CardSize.width, alignment: .topLeading)
    .frame(
      minHeight: RichTextCardLayout.minimumTextHeight,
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

  private func effectiveColorScheme(for payload: RichTextCardPayload) -> ColorScheme? {
    payload.internalColorScheme
      ?? (payload.usesAdaptiveDefaultForegroundColor ? colorScheme : nil)
  }
}

private enum RichTextCardLayout {
  static let previewLineLimit = 15
  static let textContainerInset = NSSize(width: 10, height: 10)
  static let minimumTextHeight = CardPreviewLayout.contentHeight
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

enum RichTextCardPayloadResolver {
  static func payload(for record: ClipRecord) -> RichTextCardPayload? {
    RichTextCardPayloadCache.payload(for: record) {
      resolvePayload(for: record)
    }
  }

  static func cachedPayload(for record: ClipRecord) -> RichTextCardPayload? {
    RichTextCardPayloadCache.cachedPayload(for: record)
  }

  static func prefetchPayload(for record: ClipRecord) {
    guard
      let richText = record.richText,
      let format = record.richTextFormat,
      format == .rtf,
      let cacheKey = RichTextCardPayloadCache.cacheKey(for: record),
      RichTextCardPayloadCache.cachedEntry(forKey: cacheKey) == nil
    else {
      return
    }

    let sourceAppBundleId = record.sourceAppBundleId ?? ""
    RichTextCardPayloadCache.enqueuePrefetch(forKey: cacheKey) {
      resolvePayload(
        richText: richText,
        format: format,
        sourceAppBundleId: sourceAppBundleId
      )
    }
  }

  static func preparePayloadAsync(for record: ClipRecord) async {
    guard
      let richText = record.richText,
      let format = record.richTextFormat,
      format == .rtf,
      let cacheKey = RichTextCardPayloadCache.cacheKey(for: record),
      RichTextCardPayloadCache.cachedEntry(forKey: cacheKey) == nil
    else {
      return
    }

    let sourceAppBundleId = record.sourceAppBundleId ?? ""
    await Task.detached(priority: .userInitiated) {
      let payload = resolvePayload(
        richText: richText,
        format: format,
        sourceAppBundleId: sourceAppBundleId
      )
      RichTextCardPayloadCache.storeResolved(payload, forKey: cacheKey)
    }.value
  }

  static func clearCache() {
    RichTextCardPayloadCache.clear()
  }

  private static func resolvePayload(for record: ClipRecord) -> RichTextCardPayload? {
    guard let richText = record.richText,
      let format = record.richTextFormat
    else {
      return nil
    }

    return resolvePayload(
      richText: richText,
      format: format,
      sourceAppBundleId: record.sourceAppBundleId ?? ""
    )
  }

  private static let maximumPreviewHTMLCharacterCount = 150_000

  private static func resolvePayload(
    richText: String,
    format: RichTextFormat,
    sourceAppBundleId: String
  ) -> RichTextCardPayload? {
    let boundedRichText: String
    if format == .html && richText.count > maximumPreviewHTMLCharacterCount {
      boundedRichText = String(richText.prefix(maximumPreviewHTMLCharacterCount))
    } else {
      boundedRichText = richText
    }
    guard
      let resolvedAttributedString = ClipRecordRichTextAttributedStringResolver.attributedString(
        from: boundedRichText,
        format: format
      )
    else {
      return nil
    }

    let convertedAttributedString = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: resolvedAttributedString.value,
      richText: boundedRichText,
      format: format,
      isMonospaced: MonospacedApps.isMonospaced(bundleId: sourceAppBundleId)
    )
    let previewAttributedString = RichTextCardLineLimiter.attributedString(
      from: convertedAttributedString,
      lineLimit: RichTextCardLayout.previewLineLimit
    )
    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: previewAttributedString,
      richText: boundedRichText,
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
      usesAdaptiveDefaultForegroundColor: style.usesAdaptiveDefaultForegroundColor
    )
  }
}

private enum RichTextCardPayloadCache {
  private static let cache: NSCache<NSString, RichTextCardPayloadCacheEntry> = {
    let cache = NSCache<NSString, RichTextCardPayloadCacheEntry>()
    cache.countLimit = 200
    cache.totalCostLimit = 8 * 1024 * 1024
    return cache
  }()
  private static let prefetchLock = NSLock()
  private static var inflightPrefetchKeys: Set<String> = []

  static func payload(
    for record: ClipRecord,
    resolver: () -> RichTextCardPayload?
  ) -> RichTextCardPayload? {
    guard let cacheKey = cacheKey(for: record) else {
      return resolver()
    }

    let nsKey = cacheKey as NSString
    if let entry = cache.object(forKey: nsKey) {
      return entry.payload
    }

    let payload = resolver()
    store(payload, forKey: nsKey)
    return payload
  }

  static func cachedPayload(for record: ClipRecord) -> RichTextCardPayload? {
    guard let cacheKey = cacheKey(for: record) else {
      return nil
    }
    return cache.object(forKey: cacheKey as NSString)?.payload
  }

  static func cachedEntry(forKey cacheKey: String) -> RichTextCardPayloadCacheEntry? {
    cache.object(forKey: cacheKey as NSString)
  }

  static func enqueuePrefetch(
    forKey cacheKey: String,
    resolver: @escaping @Sendable () -> RichTextCardPayload?
  ) {
    prefetchLock.lock()
    if inflightPrefetchKeys.contains(cacheKey) || inflightPrefetchKeys.count >= 8 {
      prefetchLock.unlock()
      return
    }
    inflightPrefetchKeys.insert(cacheKey)
    prefetchLock.unlock()

    Task.detached(priority: .utility) {
      let payload = resolver()
      store(payload, forKey: cacheKey as NSString)
      prefetchLock.lock()
      inflightPrefetchKeys.remove(cacheKey)
      prefetchLock.unlock()
    }
  }

  static func clear() {
    cache.removeAllObjects()
  }

  static func storeResolved(_ payload: RichTextCardPayload?, forKey cacheKey: String) {
    store(payload, forKey: cacheKey as NSString)
  }

  static func cacheKey(for record: ClipRecord) -> String? {
    guard let richText = record.richText, let format = record.richTextFormat else {
      return nil
    }

    let prefix = String(richText.prefix(96))
    let suffix = String(richText.suffix(96))
    return [
      record.id.uuidString,
      format.rawValue,
      record.sourceAppBundleId ?? "",
      "\(richText.count)",
      "\(prefix.count):\(prefix)",
      "\(suffix.count):\(suffix)",
    ].joined(separator: "|")
  }

  private static func store(_ payload: RichTextCardPayload?, forKey key: NSString) {
    let cost = max((payload?.attributedString.length ?? 0) * 16, 64)
    cache.setObject(RichTextCardPayloadCacheEntry(payload: payload), forKey: key, cost: cost)
  }
}

private final class RichTextCardPayloadCacheEntry {
  let payload: RichTextCardPayload?

  init(payload: RichTextCardPayload?) {
    self.payload = payload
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

struct RichTextCardPayload {
  let attributedString: NSAttributedString
  let backgroundColor: NSColor?
  let internalColorScheme: ColorScheme?
  let usesAdaptiveDefaultForegroundColor: Bool
}
