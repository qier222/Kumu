import SwiftUI

struct TextCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack {
      ZStack {
        VStack {
          Text(clipRecord.textContent ?? "")
            .font(.body)
            .foregroundColor(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
          Spacer()
        }.padding(8)

        CardBottomView(clipRecord: clipRecord)
      }
    }
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
