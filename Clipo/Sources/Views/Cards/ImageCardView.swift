import AppKit
import SwiftUI

struct ImageCardView: View {
  let clipboardItem: ClipRecord
  @Environment(AppState.self) private var appState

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
            if let iconData = clipboardItem.sourceAppIconData {
              Image(nsImage: NSImage(data: iconData) ?? NSImage())
                .resizable()
                .frame(width: 16, height: 16)
                .cornerRadius(4)
            } else {
              Image(systemName: "questionmark.circle")
                .resizable()
                .frame(width: 16, height: 16)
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
