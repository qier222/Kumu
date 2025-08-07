//
//  ImageCardView.swift
//  Clipo
//
//  Created by Max on 2025/7/23.
//

import AppKit
import SwiftUI

struct ImageCardView: View {
  let clipboardItem: ClipRecord
  @EnvironmentObject private var appState: AppState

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
    .onTapGesture {
      // 点击粘贴
      pasteContent()
    }
    .contextMenu {
      Button(action: pasteContent) {
        Label("粘贴到当前应用", systemImage: "doc.on.clipboard")
      }

      Button(action: copyToClipboard) {
        Label("复制到剪贴板", systemImage: "doc.on.doc")
      }

      Divider()

      Button(action: requestAccessibilityPermission) {
        Label("请求辅助功能权限", systemImage: "lock.shield")
      }
    }
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }

  // 粘贴内容到当前活跃应用
  private func pasteContent() {
    let success = clipboardItem.paste(using: appState.pasteService)

    if success {
      print("✅ 成功粘贴图片")
    } else {
      print("❌ 粘贴图片失败")
    }
  }

  // 复制到系统剪贴板
  private func copyToClipboard() {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    if let imageData = clipboardItem.imageThumbnail,
      let image = NSImage(data: imageData)
    {
      pasteboard.writeObjects([image])
      print("✅ 已复制图片到剪贴板")
    } else {
      print("❌ 复制图片失败")
    }
  }

  // 请求辅助功能权限
  private func requestAccessibilityPermission() {
    appState.pasteService.requestAccessibilityPermission()
  }
}
