import Defaults
import SwiftData
import SwiftUI

public struct ClipRecordListView: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var records: [ClipRecord]
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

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
  private func cardView(for clipRecord: ClipRecord) -> some View {
    BasicCardView(clipRecord: clipRecord) {
      if clipRecord.type == .image {
        ImageCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .color {
        ColorCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .link {
        LinkCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .richText {
        RichTextCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .files {
        FilesCardView(clipRecord: clipRecord)
      } else {
        TextCardView(clipRecord: clipRecord)
      }
    }
    .contentShape(Rectangle())
    .onTapGesture(count: 2) {
      paste(for: clipRecord)
    }
    .contextMenu {
      Button(
        action: { paste(for: clipRecord) },
        label: { Label("粘贴到当前应用", systemImage: "doc.on.clipboard") }
      )

      if clipRecord.type == .text {
        Button(
          action: { pasteAsPlainText(for: clipRecord) },
          label: { Label("粘贴为纯文本", systemImage: "doc.plaintext") }
        )
      }
    }
  }

  private func paste(for record: ClipRecord) {
    _ = Services.shared.pasteService.paste(record)
  }

  private func pasteAsPlainText(for _: ClipRecord) {
    // 预留：支持以纯文本粘贴
  }
}
