import SwiftUI

struct TextCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack(alignment: .leading) {
      Text(clipRecord.text ?? "")
        .font(.body)
        .foregroundColor(.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .padding([.top, .horizontal], 10)
    .frame(alignment: .topLeading)

    let extraInfo = "\(clipRecord.textCount ?? 0) characters"
    CardBottomView(clipRecord: clipRecord, extraInfo: extraInfo)
  }
}
