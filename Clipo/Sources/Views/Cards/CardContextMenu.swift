import SwiftUI

struct CardContextMenu: View {
  let clipRecord: ClipRecord

  var body: some View {
    Group {
      Button("粘贴") {
        _ = Services.shared.pasteService.paste(clipRecord)
      }
      .keyboardShortcut(.return, modifiers: [])
      Button("粘贴为纯文本") {
        // TODO: 粘贴为纯文本
      }
      .keyboardShortcut(.return, modifiers: [.shift])
      Divider()
      Button("预览") {
        // TODO: 预览
      }
      .keyboardShortcut(.space, modifiers: [])
      Divider()
      Button("在浏览器中打开") {
        // TODO: 在浏览器中打开
      }
      Button("添加到空间") {
        // TODO: 添加到空间
      }
      // 实用工具
      Menu("实用工具") {
        Button("全大写") {
          // TODO: 全大写
        }
        Button("全小写") {
          // TODO: 全小写
        }
        Button("首字母大写") {
          // TODO: 首字母大写
        }
        Button("扫描二维码") {
          // TODO: 首字母大写
        }
        Button("生成二维码") {
          // TODO: 生成二维码
        }
        Button("base64 编码") {
          // TODO: base64 编码
        }
        Button("base64 解码") {
          // TODO: base64 解码
        }
        Button("URL 编码") {
          // TODO: URL 编码
        }
        Button("URL 解码") {
          // TODO: URL 解码
        }
        Button("复制为其他颜色格式") {
          // TODO: 复制为其他颜色格式
        }
      }
      Divider()
      Button(role: .destructive) {
        Services.shared.clipRecordStorageService.deleteRecord(clipRecord)
      } label: {
        Text("删除")
      }
      .keyboardShortcut(.delete, modifiers: [])
    }
  }
}
