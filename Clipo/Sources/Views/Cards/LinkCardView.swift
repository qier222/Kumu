import SwiftUI

struct LinkCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack {
      VStack {
        Text(clipRecord.linkTitle ?? "")
        if let imageData = clipRecord.linkImage,
          let nsImage = NSImage(data: imageData)
        {
          Image(nsImage: nsImage)
            .resizable()
            .scaledToFit()
            .frame(height: 50)
        }
        Text(clipRecord.textContent ?? "")

        Text(URL(string: clipRecord.textContent ?? "")?.displayHost ?? "")
          .font(.caption)
          .foregroundColor(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)
        Spacer()
      }.padding(8)

      CardBottomView(clipRecord: clipRecord)

    }
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
