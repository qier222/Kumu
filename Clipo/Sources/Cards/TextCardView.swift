//
//  TextCardView.swift
//  Clipo
//
//  Created by Max on 2025/7/23.
//

import SwiftUI

struct TextCardView: View {
  let clipboardItem: ClipRecord
  @EnvironmentObject private var appState: AppState

  var body: some View {
    VStack {
      ZStack {
        VStack {
          Text(clipboardItem.textContent ?? "")
            .font(.body)
            .foregroundColor(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
          Spacer()
        }.padding(8)

        VStack {
          Spacer()

          HStack {
            if let iconData = clipboardItem.sourceAppIconData {
              Image(nsImage: NSImage(data: iconData) ?? NSImage())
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
              .font(.body)
              .foregroundColor(.primary)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(8)
          .background(.white.opacity(0.8))
        }
      }
    }
    .frame(width: 240, height: 172)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    .onTapGesture {
      // 双击粘贴
      pasteContent()
    }
    .contextMenu {
      Button(action: pasteContent) {
        Label("粘贴到当前应用", systemImage: "doc.on.clipboard")
      }

      Button(action: pasteContentDirect) {
        Label("直接插入文本", systemImage: "pencil")
      }
      .disabled(clipboardItem.type != .text)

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
      print("✅ 成功粘贴内容")
    } else {
      print("❌ 粘贴失败")
    }
  }

  // 直接插入文本到焦点元素
  private func pasteContentDirect() {
    let success = clipboardItem.pasteTextDirect(using: appState.pasteService)

    if success {
      print("✅ 成功直接插入文本")
    } else {
      print("❌ 直接插入文本失败")
    }
  }

  // 复制到系统剪贴板
  private func copyToClipboard() {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    switch clipboardItem.type {
    case .text:
      if let textContent = clipboardItem.textContent {
        pasteboard.setString(textContent, forType: .string)
      }
    case .image:
      if let imageData = clipboardItem.imageThumbnail,
        let image = NSImage(data: imageData)
      {
        pasteboard.writeObjects([image])
      }
    case .richText:
      if let richTextData = clipboardItem.richTextContent {
        pasteboard.setData(richTextData, forType: .rtf)
      }
    case .files:
      if let filePaths = clipboardItem.filesPaths {
        let filePathsText = filePaths.joined(separator: "\n")
        pasteboard.setString(filePathsText, forType: .string)
      }
    }

    print("✅ 已复制到剪贴板")
  }

  // 请求辅助功能权限
  private func requestAccessibilityPermission() {
    appState.pasteService.requestAccessibilityPermission()
  }
}
