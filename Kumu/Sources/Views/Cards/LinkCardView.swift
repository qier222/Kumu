import SwiftUI

struct LinkCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord
  private let url: URL?

  @Environment(\.colorScheme) private var colorScheme

  init(clipRecord: ClipRecord) {
    self.clipRecord = clipRecord
    self.url = URL(string: clipRecord.text ?? "")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .center, spacing: 4) {
        faviconView(size: 14)

        Text(clipRecord.linkTitle ?? url?.displayHostPort ?? "")
          .font(.system(size: 13, weight: .medium))
          .lineLimit(1)
          .truncationMode(.tail)
          .foregroundColor(.primary)
          .frame(maxWidth: .infinity, alignment: .leading)

      }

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
      if let nsImage = previewImage {
        Image(nsImage: nsImage)
          .resizable()
          .interpolation(.high)
          .scaledToFill()
          .frame(width: previewWidth, height: previewHeight)
          .cornerRadius(cornerRadius)
          .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
              .stroke(
                colorScheme == .light ? .white.opacity(0.8) : .white.opacity(0.1), lineWidth: 1)
          )
      } else {
        VStack {
          Image(systemName: "globe")
            .font(.system(size: 24, weight: .medium))
            .foregroundStyle(Color(red: 0.75, green: 0.75, blue: 0.75))
        }
        .frame(width: previewWidth, height: previewHeight)
        .background(.white)
        .clipShape(.rect(cornerRadius: cornerRadius))
      }
    }
    .padding(.horizontal, 10)
    .padding(.top, 8)
    .frame(
      height: UISizes.CardSize.height - UISizes.CardPadding - UISizes.CardBottomViewHeight,
      alignment: .topLeading)

    VStack {
      Spacer()

      CardBottomView(
        clipRecord: clipRecord,
        title: L10n.shared["card.title_link"]
      )
    }
  }

  @ViewBuilder
  private func faviconView(size: CGFloat) -> some View {
    if let faviconImage {
      Image(nsImage: faviconImage)
        .resizable()
        .interpolation(.high)
        .scaledToFill()
        .frame(width: size, height: size)
        .clipped()
        .clipShape(.rect(cornerRadius: min(size / 4, 6)))
    }
  }

  private var faviconImage: NSImage? {
    if let path = clipRecord.linkFaviconFilePath,
      let image = LinkFaviconFileStorage.shared.loadFavicon(path: path)
    {
      return image
    }

    if let favicon = clipRecord.linkFavicon {
      return ImageRenderCache.shared.image(
        forKey: "link-favicon-data:\(clipRecord.id.uuidString):\(favicon.count)",
        data: favicon
      )
    }

    return nil
  }

  private var previewImage: NSImage? {
    guard let imageData = clipRecord.linkImage else {
      return nil
    }

    return ImageRenderCache.shared.image(
      forKey: "link-preview:\(clipRecord.id.uuidString):\(imageData.count)",
      data: imageData
    )
  }
}
