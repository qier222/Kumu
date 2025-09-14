import SwiftUI

struct LinkCardView: View {
  let clipRecord: ClipRecord
  private let url: URL?

  @Environment(\.colorScheme) private var colorScheme

  init(clipRecord: ClipRecord) {
    self.clipRecord = clipRecord
    self.url = URL(string: clipRecord.text ?? "")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(clipRecord.linkTitle ?? url?.displayHostPort ?? "")
        .font(.system(size: 13, weight: .medium))
        .lineLimit(1)
        .truncationMode(.tail)
        .foregroundColor(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)

      Text(url?.displayHostPortWithPath ?? "")
        .font(.system(size: 10, weight: .medium))
        .foregroundColor(.secondary)
        .lineLimit(1)
        .truncationMode(.tail)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 5)

      let cornerRadius: CGFloat = 10
      let previewWidth = UISizes.CardSize.width - UISizes.CardPadding * 2
      let previewHeight: CGFloat = 132
      if let imageData = clipRecord.linkImage,
        let nsImage = NSImage(data: imageData)
      {
        Image(nsImage: nsImage)
          .resizable()
          .interpolation(.high)
          .scaledToFill()
          .frame(width: previewWidth, height: previewHeight)
          // .background(.white)
          .cornerRadius(cornerRadius)
          .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
              .stroke(
                colorScheme == .light ? .white.opacity(0.8) : .white.opacity(0.1), lineWidth: 1)
          )
      } else {
        VStack {
          let favicon = clipRecord.linkFavicon
          if let favicon = favicon, let nsImage = NSImage(data: favicon) {
            Image(nsImage: nsImage)
              .resizable()
              .scaledToFit()
              .frame(width: 24, height: 24)
          } else {
            Image(systemName: "globe")
              .font(.system(size: 24))
              .foregroundColor(Color(red: 0.75, green: 0.75, blue: 0.75))
          }
        }
        .frame(width: previewWidth, height: previewHeight)
        .background(.white)
        .cornerRadius(cornerRadius)
      }
    }
    .padding(.horizontal, 10)
    .padding(.top, 8)
    .frame(
      height: UISizes.CardSize.height - UISizes.CardPadding - UISizes.CardBottomViewHeight,
      alignment: .topLeading)

    VStack {
      Spacer()

      let scheme = url?.scheme?.uppercased()
      CardBottomView(
        clipRecord: clipRecord, title: String(localized: "card.title_link"), extraInfo: scheme)
    }
  }
}
