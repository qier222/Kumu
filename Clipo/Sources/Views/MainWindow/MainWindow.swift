import AppKit
import SwiftData
import SwiftUI

public struct MainWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var items: [ClipRecord]
  @Environment(AppState.self) private var appState
  @AppStorage(Preferences.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public init() {}

  public var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom
    let axes: Axis.Set = isHorizontal ? .horizontal : .vertical

    ScrollView(axes, showsIndicators: false) {
      if isHorizontal {
        LazyHStack(spacing: 8) {
          ForEach(items, id: \.id) { item in
            cardView(for: item)
          }
        }
        .padding(8)
      } else {
        LazyVStack(spacing: 8) {
          ForEach(items, id: \.id) { item in
            cardView(for: item)
          }
        }
        .padding(8)
      }
    }
    .background(.clear)
    .background(
      VisualEffectView(material: .menu, blendingMode: .behindWindow)
    )
    .cornerRadius(26)
    .onChange(of: panelDockEdge) { _, _ in
      appState.mainWindowManager.updateWindowFrameForDockEdgeChange()
    }
    .preferredColorScheme(.light)
  }

  @ViewBuilder
  private func cardView(for item: ClipRecord) -> some View {
    Group {
      if item.type == .image {
        ImageCardView(clipboardItem: item)
      } else {
        TextCardView(clipboardItem: item)
      }
    }
    .contentShape(Rectangle())
    .onTapGesture(count: 2) {
      paste(for: item)
    }
    .contextMenu {
      Button(
        action: { paste(for: item) },
        label: { Label("粘贴到当前应用", systemImage: "doc.on.clipboard") }
      )

      if item.type == .text {
        Button(
          action: { pasteAsPlainText(for: item) },
          label: { Label("粘贴为纯文本", systemImage: "doc.plaintext") }
        )
      }
    }
  }

  private func paste(for item: ClipRecord) {
    let success = item.paste(using: appState.pasteService)
    if success {
      print("✅ 成功粘贴内容")
      appState.mainWindowManager.hide()
    } else {
      print("❌ 粘贴失败")
    }
  }

  private func pasteAsPlainText(for item: ClipRecord) {
    let success = item.pasteTextDirect(using: appState.pasteService)
    if success {
      print("✅ 成功直接插入文本")
      appState.mainWindowManager.hide()
    } else {
      print("❌ 直接插入文本失败")
    }
  }
}
