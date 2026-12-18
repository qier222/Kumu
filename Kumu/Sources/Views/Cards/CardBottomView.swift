import SwiftUI

struct CardBottomView: View {
  let clipRecord: ClipRecord
  let extraInfo: String?
  let title: String
  @Environment(\.colorScheme) private var colorScheme

  init(clipRecord: ClipRecord, title: String, extraInfo: String? = nil) {
    self.clipRecord = clipRecord
    self.extraInfo = extraInfo
    self.title = title
  }

  var body: some View {
    HStack(alignment: .center, spacing: 4) {
      // Icon
      if let bundleId = clipRecord.sourceAppBundleId,
        let icon = AppIconProvider.icon(forBundleId: bundleId)
      {
        Image(nsImage: icon)
          .resizable()
          .interpolation(.high)
          .antialiased(true)
          .frame(width: 36, height: 36)
        // .shadow(
        //   color: Color.black.opacity(0.12),
        //   radius: 4,
        //   x: 0,
        //   y: 2
        // )
      } else {
        Image(systemName: "questionmark.circle")
          .resizable()
          .frame(width: 36, height: 36)
          .cornerRadius(8)
      }

      // Type and time and extra info
      VStack(alignment: .leading) {
        Text(title)
          .font(.system(size: 14, weight: .medium))
          .foregroundColor(.primary)
          .frame(alignment: .leading)

        HStack {
          Text(clipRecord.createdAt.relativeDescription())
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(.secondary)
            .frame(alignment: .leading)

          Spacer()

          if let extraInfo = extraInfo {
            Text(extraInfo)
              .font(.system(size: 10, weight: .medium))
              .foregroundColor(.secondary)
              .frame(alignment: .trailing)
          }
        }
      }.frame(maxWidth: .infinity, alignment: .center)
    }
    .padding([.trailing], 10)
    .padding([.leading], 7)
    .frame(height: UISizes.CardBottomViewHeight)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
