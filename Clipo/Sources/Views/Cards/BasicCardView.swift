import SwiftUI

struct BasicCardView<Content: View>: View {
  let clipRecord: ClipRecord
  let content: Content
  @State private var extraInfo: String? = nil

  init(clipRecord: ClipRecord, @ViewBuilder content: () -> Content) {
    self.clipRecord = clipRecord
    self.content = content()
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      content
    }
    .frame(width: UISizes.CardSize.width, height: UISizes.CardSize.height, alignment: .topLeading)
    .background(.white.opacity(0.75))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
