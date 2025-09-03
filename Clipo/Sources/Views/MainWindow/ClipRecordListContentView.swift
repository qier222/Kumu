import Defaults
import SwiftData
import SwiftUI

struct ClipRecordListContentView: View {
  @Environment(AppState.self) private var appState

  var body: some View {
    ContentView(selectedClipSpace: appState.selectedClipSpace)
  }
}

private struct ContentView: View {
  let selectedClipSpace: ClipSpace?
  @Query private var records: [ClipRecord]
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  init(selectedClipSpace: ClipSpace?) {
    self.selectedClipSpace = selectedClipSpace

    // 根据选择的空间动态设置查询条件
    if let space = selectedClipSpace, space.id != historyClipSpace.id {
      // 查询特定空间的记录
      let spaceId = space.id
      _records = Query(
        filter: #Predicate<ClipRecord> { record in
          record.space?.id == spaceId
        },
        sort: \ClipRecord.createdAt,
        order: .reverse
      )
    } else {
      // 查询所有记录（historyClipSpace 或 nil）
      _records = Query(
        sort: \ClipRecord.createdAt,
        order: .reverse
      )
    }
  }

  var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom
    if isHorizontal {
      HorizontalList(records: records)
    } else {
      VerticalList(records: records)
    }

    // Bottom safe area
    HStack {}.frame(width: 1, height: 44)
  }
}

private struct CardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    BasicCardView(clipRecord: clipRecord) {
      if clipRecord.type == .image {
        ImageCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .color {
        ColorCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .link {
        LinkCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .richText {
        TextCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .files {
        FilesCardView(clipRecord: clipRecord)
      } else {
        TextCardView(clipRecord: clipRecord)
      }
    }
  }
}

private struct HorizontalList: View {
  let records: [ClipRecord]

  var body: some View {
    let columns = Array(
      repeating: GridItem(
        .fixed(UISizes.CardSize.width),
        spacing: UISizes.CardMargin,
        alignment: .topLeading
      ),
      count: MainWindowManager.getHorizontalCardCount()
    )

    LazyVGrid(columns: columns, alignment: .leading, spacing: UISizes.CardMargin) {
      ForEach(records, id: \.id) { record in
        CardView(clipRecord: record)
      }
    }
    .padding(.horizontal, UISizes.CardMargin)
    .padding(.vertical, UISizes.CardMargin)
  }
}

private struct VerticalList: View {
  let records: [ClipRecord]

  var body: some View {
    LazyVStack(spacing: 8) {
      ForEach(records, id: \.id) { record in
        CardView(clipRecord: record)
      }
    }
    .padding(.horizontal, UISizes.CardMargin)
  }
}
