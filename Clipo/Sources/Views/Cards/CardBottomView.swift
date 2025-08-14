import SwiftUI

struct CardBottomView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack {
      Spacer()
      HStack {
        if let bundleId = clipRecord.sourceAppBundleId,
          let icon = AppIconProvider.icon(forBundleId: bundleId)
        {
          Image(nsImage: icon)
            .resizable()
            .frame(width: 24, height: 24)
            .cornerRadius(8)
            .shadow(
              color: Color.black.opacity(0.16),
              radius: 6,
              x: 0,
              y: 2
            )
        } else {
          Image(systemName: "questionmark.circle")
            .resizable()
            .frame(width: 24, height: 24)
            .cornerRadius(8)
        }
        Text(clipRecord.sourceApp ?? "Unknown")
          .font(.caption)
          .foregroundColor(.white)
          .shadow(radius: 2)
        Spacer()
        Text(clipRecord.type == .text ? "Text" : "Image")
          .font(.caption)
          .foregroundColor(.white)
      }
      .padding(6)
      .background(.black.opacity(0.5))
      .cornerRadius(8)
    }
  }
}
