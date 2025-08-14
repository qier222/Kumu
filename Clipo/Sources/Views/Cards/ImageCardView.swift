import AppKit
import SwiftUI

struct ImageCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      VStack(alignment: .leading, spacing: 8) {
        Text("\(clipRecord.imageWidth ?? 0)x\(clipRecord.imageHeight ?? 0)")
          .font(.caption)
          .foregroundColor(.gray)
      }

      ZStack {
        if let imageData = clipRecord.imageThumbnail,
          let nsImage = NSImage(data: imageData)
        {
          Image(nsImage: nsImage)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 120)
        } else {
          // 显示占位符图片或错误状态
          RoundedRectangle(cornerRadius: 8)
            .fill(Color.gray.opacity(0.3))
            .frame(maxWidth: .infinity, maxHeight: 120)
            .overlay(
              Text("图片加载失败")
                .foregroundColor(.gray)
                .font(.caption)
            )
        }

        CardBottomView(clipRecord: clipRecord)
      }
    }
    .padding(8)
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
