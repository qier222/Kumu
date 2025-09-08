import Defaults
import SwiftData
import SwiftUI

struct ClipRecordListContentView: View {
  @Environment(AppState.self) private var appState

  var body: some View {
    ContentView(selectedClipSpace: appState.selectedClipSpace, searchQuery: appState.searchQuery)
  }
}

private struct ContentView: View {
  let selectedClipSpace: ClipSpace
  let searchQuery: String
  @Query private var records: [ClipRecord]
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  init(selectedClipSpace: ClipSpace, searchQuery: String) {
    self.selectedClipSpace = selectedClipSpace
    self.searchQuery = searchQuery

    let spaceId = selectedClipSpace.id

    // Query records by search query
    if !searchQuery.isEmpty {
      _records = Query(
        filter: #Predicate<ClipRecord> { record in
          (record.text?.localizedStandardContains(searchQuery) == true)
            || (record.linkTitle?.localizedStandardContains(searchQuery) == true)
            || (record.sourceApp?.localizedStandardContains(searchQuery) == true)
        },
        sort: \ClipRecord.lastPasteAt,
        order: .reverse
      )
      return
    }

    // Query records by space id
    if selectedClipSpace.id != historyClipSpace.id {
      _records = Query(
        filter: #Predicate<ClipRecord> { record in
          record.space?.id == spaceId
        },
        sort: \ClipRecord.lastPasteAt,
        order: .reverse
      )
    }

    // Query history records
    else {
      if searchQuery.isEmpty {
        _records = Query(
          filter: #Predicate<ClipRecord> { record in
            (record.hiddenInHistory ?? false) == false
          },
          sort: \ClipRecord.lastPasteAt,
          order: .reverse
        )
      }
    }
  }

  var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom

    // Top safe area
    HStack {}.frame(width: 1, height: 40)

    if records.isEmpty {
      let text = searchQuery.isEmpty ? "\(selectedClipSpace.name) is empty" : "No results found"
      Text(text)
        .foregroundColor(.secondary)
        .font(.largeTitle)
        .padding(.top, 116)
    }

    if isHorizontal {
      HorizontalList(records: records)
    } else {
      VerticalList(records: records)
    }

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
