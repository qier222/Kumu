import SwiftUI

struct TextCardView: View {
  let clipRecord: ClipRecord

  private var displayText: String {
    guard let text = clipRecord.text, !text.isEmpty else { return "" }
    let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(
      of: "\r", with: "\n")
    let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    return lines.prefix(15).joined(separator: "\n")
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading) {
        Text(displayText)
          .font(.body)
          .foregroundColor(.primary)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
          .monospaced(MonospacedApps.isMonospaced(bundleId: clipRecord.sourceAppBundleId ?? ""))
      }
      .padding([.top, .horizontal], 10)
    }
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
    }
    .allowsHitTesting(false)
    .scrollEdgeEffectStyle(.soft, for: .bottom)
    .safeAreaBar(
      edge: .bottom,
      content: {
        let extraInfo = String(
          format: String(localized: "card.info_characters"), clipRecord.textCount ?? 0)
        CardBottomView(
          clipRecord: clipRecord, title: String(localized: "card.title_text"), extraInfo: extraInfo)
      }
    )
  }
}
