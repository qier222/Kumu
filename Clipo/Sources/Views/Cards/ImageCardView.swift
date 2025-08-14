import AppKit
import SwiftUI

struct ImageCardView: View {
  let clipboardItem: ClipRecord

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ZStack {
        if let imageData = clipboardItem.imageThumbnail,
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

        // 来源应用信息
        VStack {
          Spacer()
          HStack {
            if let bundleId = clipboardItem.sourceAppBundleId,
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
            Text(clipboardItem.sourceApp ?? "Unknown")
              .font(.caption)
              .foregroundColor(.white)
              .shadow(radius: 2)
            Spacer()
          }
          .padding(6)
          .background(.black.opacity(0.5))
          .cornerRadius(8)
        }
      }
    }
    .padding(8)
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
