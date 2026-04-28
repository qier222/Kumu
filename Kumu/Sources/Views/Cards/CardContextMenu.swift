import SwiftData
import SwiftUI

struct CardContextMenu: View {
  @ObservedObject private var l10n = L10n.shared
  @Environment(AppState.self) private var appState
  let clipRecord: ClipRecord
  private let pasteService = Services.shared.pasteService
  @Query(
    sort: [
      SortDescriptor(\ClipSpace.sortOrder, order: .forward),
      SortDescriptor(\ClipSpace.createdAt, order: .forward),
    ]
  ) private var spaces: [ClipSpace]

  var body: some View {
    Group {
      // 复制和粘贴
      Button {
        Services.shared.pasteService.paste(clipRecord)
      } label: {
        Label(L10n.shared["menu.paste"], systemImage: "document.on.clipboard")
      }
      .keyboardShortcut(.return, modifiers: [])

      Button {
        pasteService.pasteAsPlainText(clipRecord)
      } label: {
        Label(L10n.shared["menu.paste_as_plain_text"], systemImage: "text.justify.left")
      }
      .keyboardShortcut(.return, modifiers: [.command])
      .disabled(!pasteService.canPasteAsPlainText(clipRecord))

      Button {
        Services.shared.pasteService.copyToPasteboard(clipRecord)
      } label: {
        Label(L10n.shared["menu.copy"], systemImage: "document.on.document")
      }

      // Button {
      //   // TODO: 复制为纯文本
      // } label: {
      //   Label("复制为纯文本", systemImage: "document.on.document")
      // }

      Divider()

      // 增删查改
      Button(role: .destructive) {
        let recordID = clipRecord.id
        let deleteMode: ClipRecordDeleteMode =
          appState.selectedClipSpace.id == historyClipSpace.id ? .history : .permanent
        Task {
          await Services.shared.clipRecordStorageService.deleteRecord(
            id: recordID,
            mode: deleteMode
          )
        }
      } label: {
        Label(L10n.shared["menu.delete"], systemImage: "trash")
      }
      .keyboardShortcut(.delete, modifiers: [])

      // 添加到空间
      Divider()
      Menu {
        ForEach(spaces, id: \.id) { space in
          Button {
            let recordID = clipRecord.id
            let spaceID = space.id
            Task {
              await Services.shared.clipSpaceStorageService.moveRecordToSpace(
                recordID: recordID,
                spaceID: spaceID
              )
            }
          } label: {
            if clipRecord.space?.id == space.id {
              Image(systemName: "checkmark")
            }
            Text("\(space.icon) \(space.name)")
          }
        }

        Divider()

        Button {
          let recordID = clipRecord.id
          Task {
            guard let newSpaceID = await Services.shared.clipSpaceStorageService.createSpace() else {
              return
            }
            await Services.shared.clipSpaceStorageService.moveRecordToSpace(
              recordID: recordID,
              spaceID: newSpaceID
            )
          }
        } label: {
          Label(L10n.shared["menu.new_space"], systemImage: "plus")
        }
      } label: {
        Label(L10n.shared["menu.add_to_space"], systemImage: "circle.hexagonpath")
      }

      // 实用工具以及针对不同卡片的操作
      // Divider()
      // Button {
      //   // TODO: 在浏览器中打开
      // } label: {
      //   Label("在浏览器中打开", systemImage: "safari")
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

      // Divider()

      // 预览和分享
      // Button {
      //   // TODO: 预览
      // } label: {
      //   Label("预览", systemImage: "eye")
      // }
      // .keyboardShortcut(.space, modifiers: [])

      // Button {
      //   // TODO: 分享
      // } label: {
      //   Label("分享", systemImage: "square.and.arrow.up")
      // }
    }
  }
}
