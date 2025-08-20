import SwiftUI

let typeMap: [ClipRecordType: String] = [
  .text: "Text",
  .image: "Image",
  .files: "Files",
  .richText: "Rich Text",
  .color: "Color",
]

struct CardBottomView: View {
  let clipRecord: ClipRecord

  var body: some View {
    ZStack {
      VStack {
        Spacer()

        HStack {
          if let bundleId = clipRecord.sourceAppBundleId,
            let icon = AppIconProvider.icon(forBundleId: bundleId)
          {
            Image(nsImage: icon)
              .resizable()
              .frame(width: 32, height: 32)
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
              .frame(width: 32, height: 32)
              .cornerRadius(8)
          }
          VStack {
            Text(typeMap[clipRecord.type] ?? "Unknown")
              .font(.system(size: 12))
              .foregroundColor(.white)
              .shadow(radius: 2)
              .frame(alignment: .leading)
            Text(clipRecord.createdAt.formatted(date: .abbreviated, time: .omitted))
              .font(.system(size: 8))
              .foregroundColor(.white)
              .shadow(radius: 1)
              .frame(alignment: .leading)
          }
          Spacer()
        }
        .padding(10)
        .background(.black.opacity(0.5))
      }
    }
  }
}
