import Defaults
import SwiftUI

struct TextCardView: View {
  @ObservedObject private var l10n = L10n.shared
  @Default(.improveListScrollingPerformance) private var improveListScrollingPerformance: Bool
  let clipRecord: ClipRecord

  private var displayText: String {
    guard let text = clipRecord.text, !text.isEmpty else { return "" }
    let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(
      of: "\r", with: "\n")
    let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    return lines.prefix(15).joined(separator: "\n")
  }

  var body: some View {
    switch CardContentPresentation.presentation(
      improvesListScrollingPerformance: improveListScrollingPerformance
    ) {
    case .fixed:
      fixedCard
    case .scrollEdgeFade:
      scrollEdgeFadeCard
    }
  }

  private var textContent: some View {
    Text(displayText)
      .font(.body)
      .foregroundColor(.primary)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .monospaced(MonospacedApps.isMonospaced(bundleId: clipRecord.sourceAppBundleId ?? ""))
      .padding([.top, .horizontal], 10)
  }

  private var fixedCard: some View {
    ZStack(alignment: .bottomLeading) {
      textContent
        .frame(
          width: UISizes.CardSize.width,
          height: CardPreviewLayout.contentHeight,
          alignment: .topLeading
        )
        .clipped()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

      bottomView
    }
    .allowsHitTesting(false)
  }

  private var scrollEdgeFadeCard: some View {
    ScrollView {
      textContent
    }
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
    }
    .allowsHitTesting(false)
    .scrollEdgeEffectHidden(false, for: .all)
    .safeAreaBar(
      edge: .bottom,
      content: {
        bottomView
      }
    )
  }

  private var bottomView: some View {
    let extraInfo = String(
      format: L10n.shared["card.info_characters"], clipRecord.textCount ?? 0)
    return CardBottomView(
      clipRecord: clipRecord, title: L10n.shared["card.title_text"], extraInfo: extraInfo)
  }
}
