import SwiftUI

struct TextCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack {
      VStack {
        Text(clipRecord.textContent ?? "")
          .font(.body)
          .foregroundColor(.primary)
          .frame(maxWidth: .infinity, alignment: .leading)
        Spacer()
      }.padding(10)

      CardBottomView(clipRecord: clipRecord)
    }
    .frame(width: UISizes.CardSize.width, height: UISizes.CardSize.height)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
