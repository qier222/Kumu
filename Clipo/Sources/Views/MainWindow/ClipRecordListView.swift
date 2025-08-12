import SwiftData
import SwiftUI

public struct ClipRecordListView: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var records: [ClipRecord]
  @Environment(AppState.self) private var appState
  @AppStorage(Preferences.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public init() {}

  public var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom
    let axes: Axis.Set = isHorizontal ? .horizontal : .vertical

    ScrollView(axes, showsIndicators: false) {
      if isHorizontal {
        LazyHStack(spacing: 8) {
          ForEach(records, id: \.id) { record in
            cardView(for: record)
          }
        }
        .padding(8)
      } else {
        LazyVStack(spacing: 8) {
          ForEach(records, id: \.id) { record in
            cardView(for: record)
          }
        }
        .padding(8)
      }
    }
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

  private func paste(for record: ClipRecord) {
    _ = appState.pasteService.paste(record, context: modelContext)
  }

  private func pasteAsPlainText(for _: ClipRecord) {
    // 预留：支持以纯文本粘贴
  }
}
