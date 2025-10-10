import Defaults
import Logging
import SwiftData
import SwiftUI

struct ClipRecordListContentView: View {
  @Environment(AppState.self) private var appState

  var body: some View {
    ContentView(
      selectedClipSpace: appState.selectedClipSpace,
      searchQuery: appState.searchQuery,
      selectedClipRecord: appState.selectedClipRecord,
      selectClipRecord: { record in
        appState.selectClipRecord(record)
      },
      appState: appState
    )
  }
}

private struct ContentView: View {
  let selectedClipSpace: ClipSpace
  let searchQuery: String
  let selectedClipRecord: ClipRecord?
  let selectClipRecord: (ClipRecord?) -> Void
  let appState: AppState
  @Query private var records: [ClipRecord]
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge
  private let logger = Logger(label: "com.getclipo.scroll")

  init(
    selectedClipSpace: ClipSpace,
    searchQuery: String,
    selectedClipRecord: ClipRecord?,
    selectClipRecord: @escaping (ClipRecord?) -> Void,
    appState: AppState,
  ) {
    self.selectedClipSpace = selectedClipSpace
    self.searchQuery = searchQuery
    self.selectClipRecord = selectClipRecord
    self.selectedClipRecord = selectedClipRecord
    self.appState = appState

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

    ScrollViewReader { proxy in
      VStack(spacing: 0) {
        // Top safe area
        HStack {}.frame(width: 1, height: 48)
          .id("top")

        if records.isEmpty {
          let text =
            searchQuery.isEmpty
            ? String(format: String(localized: "card_list.space_is_empty"), selectedClipSpace.name)
            : String(localized: "card_list.no_results_found")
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

        if records.count >= 15 {
          HStack {
            Button(action: {
              scrollToTop(proxy)
            }) {
              Text(String(localized: "card_list.back_to_top"))
                .foregroundStyle(.secondary)
                .font(.system(size: 13, weight: .medium))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .contentShape(.capsule)
            .controlSize(.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
          }
          .padding(.vertical, 16)
        }
      }
      .onReceive(
        NotificationCenter.default.publisher(for: Notifications.ClipRecordListScrollToTop.name)
      ) { _ in
        logger.info("📜 Received clip record list scroll to top notification")
        scrollToTop(proxy)
      }
    }
    .onAppear {
      selectClipRecord(records.first)
    }
    .onShortcut("ArrowRight") {
      logger.info("Pressed ArrowRight")
      // logger.info("Selected clip record: \(selectedClipRecord?.id)")
      // guard let selectedClipRecord = selectedClipRecord ?? records.first else { return }
      // let nextClipRecord = records.first(where: { $0.id > selectedClipRecord.id })
      // logger.info("Selected next clip record: \(nextClipRecord?.id)")
      // appState.selectClipRecord(nextClipRecord)
    }
  }

  private func scrollToTop(_ proxy: ScrollViewProxy) {
    withAnimation(.easeInOut(duration: 0.3)) {
      proxy.scrollTo("top", anchor: .top)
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
