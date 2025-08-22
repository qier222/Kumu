import SwiftUI

struct TextCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack {
      Text(clipRecord.text ?? "")
        .font(.body)
        .foregroundColor(.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }.padding([.top, .horizontal], 10)

    let extraInfo = "\(clipRecord.textCount ?? 0) characters"
    CardBottomView(clipRecord: clipRecord, extraInfo: extraInfo)
  }
}
