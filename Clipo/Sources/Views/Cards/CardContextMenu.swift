import SwiftData
import SwiftUI

struct CardContextMenu: View {
  let clipRecord: ClipRecord
  @Query(sort: \ClipSpace.createdAt, order: .forward) private var spaces: [ClipSpace]

  var body: some View {
    Group {
      // 复制和粘贴
      Button("粘贴") {
        _ = Services.shared.pasteService.paste(clipRecord)
      }
      .keyboardShortcut(.return, modifiers: [])
      // Button("粘贴为纯文本") {
      //   // TODO: 粘贴为纯文本
      // }
      // .keyboardShortcut(.return, modifiers: [.shift])
      // Button("复制") {
      //   // TODO: 复制
      // }
      // Button("复制为纯文本") {
      //   // TODO: 复制为纯文本
      // }
      Divider()

      // 增删查改
      Button(role: .destructive) {
        Services.shared.clipRecordStorageService.deleteRecord(clipRecord)
      } label: {
        Text("删除")
      }
      .keyboardShortcut(.delete, modifiers: [])

      // 添加到空间
      Divider()
      Menu("添加到空间") {
        ForEach(spaces, id: \.id) { space in
          Button {
            Services.shared.clipSpaceStorageService.moveRecordToSpace(
              record: clipRecord, space: space)
          } label: {
            if clipRecord.space?.id == space.id {
              Image(systemName: "checkmark")
            }
            Text("\(space.icon) \(space.name)")
          }
        }

        Divider()

        Button("新空间") {
          let newSpace = Services.shared.clipSpaceStorageService.createSpace()
          Services.shared.clipSpaceStorageService.moveRecordToSpace(
            record: clipRecord, space: newSpace)
        }
      }

      // 实用工具以及针对不同卡片的操作
      // Divider()
      // Button("在浏览器中打开") {
      //   // TODO: 在浏览器中打开
      // }
      // Menu("实用工具") {
      //   Button("全大写") {
      //     // TODO: 全大写
      //   }
      //   Button("全小写") {
      //     // TODO: 全小写
      //   }
      //   Button("首字母大写") {
      //     // TODO: 首字母大写
      //   }
      //   Button("扫描二维码") {
      //     // TODO: 首字母大写
      //   }
      //   Button("生成二维码") {
      //     // TODO: 生成二维码
      //   }
      //   Button("base64 编码") {
      //     // TODO: base64 编码
      //   }
      //   Button("base64 解码") {
      //     // TODO: base64 解码
      //   }
      //   Button("URL 编码") {
      //     // TODO: URL 编码
      //   }
      //   Button("URL 解码") {
      //     // TODO: URL 解码
      //   }
      //   Button("复制为其他颜色格式") {
      //     // TODO: 复制为其他颜色格式
      //   }
      // }

      // 预览和分享
      // Button("预览") {
      //   // TODO: 预览
      // }
      // .keyboardShortcut(.space, modifiers: [])
    }
  }
}
