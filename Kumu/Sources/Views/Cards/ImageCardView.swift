import AppKit
import SwiftUI

struct ImageCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord
  private let format: String?

  init(clipRecord: ClipRecord) {
    self.clipRecord = clipRecord
    self.format = clipRecord.imageFormat?.rawValue.uppercased()
  }

  var body: some View {
    VStack(spacing: 0) {
      let area = CGSize(width: UISizes.CardContentWidth, height: 164)

      if let nsImage = thumbnailImage {
        let shouldScaleDown = nsImage.size.width > area.width || nsImage.size.height > area.height
        ZStack {
          MosaicBackgroundView()
            .frame(width: area.width, height: area.height)
          if shouldScaleDown {
            Image(nsImage: nsImage)
              .resizable()
              .scaledToFit()
              .frame(maxWidth: area.width, maxHeight: area.height)
          } else {
            Image(nsImage: nsImage)
              .frame(maxWidth: area.width, maxHeight: area.height)
          }
        }
      } else {
        // 显示占位符图片或错误状态
        RoundedRectangle(cornerRadius: 8)
          .fill(Color.gray.opacity(0.3))
          .frame(width: area.width, height: area.height)
          .overlay(
            Text(L10n.shared["card.image_load_failed"])
              .foregroundColor(.gray)
              .font(.caption)
          )
      }
    }.padding(10)

    VStack {
      Spacer()

      let title =
        format != nil
        ? String(format: L10n.shared["card.title_image_with_format"], format!)
        : L10n.shared["card.title_image"]

      CardBottomView(
        clipRecord: clipRecord,
        title: title,
        extraInfo: "\(clipRecord.imageWidth ?? 0)x\(clipRecord.imageHeight ?? 0)",
      )
    }
  }

  private var thumbnailImage: NSImage? {
    guard let imageData = clipRecord.imageThumbnail else {
      return nil
    }

    return ImageRenderCache.shared.image(
      forKey: "image-card-thumbnail:\(clipRecord.id.uuidString):\(imageData.count)",
      data: imageData
    )
  }
}

private struct MosaicBackgroundView: View {
  let squareSize: CGFloat
  let grayColor: Color

  @Environment(\.colorScheme) private var colorScheme

  init(squareSize: CGFloat = 4, grayColor: Color = .gray.opacity(0.28)) {
    self.squareSize = squareSize
    self.grayColor = grayColor
  }

  var body: some View {
    Canvas { context, size in
      let columns = Int(ceil(size.width / squareSize))
      let rows = Int(ceil(size.height / squareSize))

      for row in 0..<rows {
        for col in 0..<columns where (row + col) % 2 == 1 {
          // 左上角 (0,0) 为透明，交替为灰色
          let rect = CGRect(
            x: CGFloat(col) * squareSize,
            y: CGFloat(row) * squareSize,
            width: squareSize,
            height: squareSize
          )
          context.fill(
            Path(rect),
            with: .color(colorScheme == .light ? .black.opacity(0.06) : .white.opacity(0.06)))
        }
      }
    }
    .drawingGroup(opaque: false)
  }
}
