import SwiftUI

struct TextCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    ScrollView {
      VStack(alignment: .leading) {
        Text(clipRecord.text ?? "")
          .font(.body)
          .foregroundColor(.primary)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
        let extraInfo = "\(clipRecord.textCount ?? 0) characters"
        CardBottomView(clipRecord: clipRecord, extraInfo: extraInfo)
      }
    )
  }
}
