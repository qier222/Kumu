import Defaults
import Logging
import SwiftData
import SwiftUI

private enum ScrollAnchor {
  static let top = "top"
  static let bottom = "bottom"
}

struct ClipRecordListContentView: View {
  @Environment(AppState.self) private var appState
  @ObservedObject private var l10n = L10n.shared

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
  @ObservedObject private var l10n = L10n.shared
  let selectedClipSpace: ClipSpace
  let searchQuery: String
  let selectedClipRecord: ClipRecord?
  let selectClipRecord: (ClipRecord?) -> Void
  let appState: AppState
  @Query private var records: [ClipRecord]
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge
  private let logger = Logger(label: Constants.loggerLabel("scroll"))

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

    // 按搜索词查询记录
    if !searchQuery.isEmpty {
      if selectedClipSpace.id == historyClipSpace.id {
        _records = Query(
          filter: #Predicate<ClipRecord> { record in
            (record.hiddenInHistory ?? false) == false
          },
          sort: \ClipRecord.lastPasteAt,
          order: .reverse
        )
      } else {
        _records = Query(
          filter: #Predicate<ClipRecord> { record in
            record.space?.id == spaceId
          },
          sort: \ClipRecord.lastPasteAt,
          order: .reverse
        )
      }
      return
    }

    // 按空间查询记录
    if selectedClipSpace.id != historyClipSpace.id {
      _records = Query(
        filter: #Predicate<ClipRecord> { record in
          record.space?.id == spaceId
        },
        sort: [
          SortDescriptor(\ClipRecord.spaceAddedAt, order: .reverse),
          SortDescriptor(\ClipRecord.lastPasteAt, order: .reverse),
          SortDescriptor(\ClipRecord.createdAt, order: .reverse),
        ]
      )
    }

    // 查询历史记录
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

  private var displayedRecords: [ClipRecord] {
    guard !searchQuery.isEmpty else {
      return records
    }

    return records.filter { record in
      record.text?.localizedStandardContains(searchQuery) == true
        || record.linkTitle?.localizedStandardContains(searchQuery) == true
        || record.sourceApp?.localizedStandardContains(searchQuery) == true
    }
  }

  var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom
    let records = displayedRecords
    // 动作面板功能尚未完成，暂时关闭选中卡片的快捷键入口。
    /*
    let canOpenSelectedClipRecordActions =
      selectedClipRecord.map { ClipRecordActionResolver.hasActions(for: $0) } ?? false
    */
    let content = ScrollViewReader { proxy in
      VStack(spacing: 0) {
        // 顶部安全区
        HStack {}.frame(width: 1, height: 48)
          .id(ScrollAnchor.top)

        if records.isEmpty {
          let text =
            searchQuery.isEmpty
            ? String(format: L10n.shared["card_list.space_is_empty"], selectedClipSpace.name)
            : L10n.shared["card_list.no_results_found"]
          Text(text)
            .foregroundColor(.secondary)
            .font(.largeTitle)
            .padding(.top, 116)
        }

        if isHorizontal {
          HorizontalList(
            records: records,
            onDelete: { record in
              deleteClipRecord(record)
            }
          )
        } else {
          VerticalList(
            records: records,
            onDelete: { record in
              deleteClipRecord(record)
            }
          )
        }

        if records.count >= 15 {
          HStack {
            Button(action: {
              scrollToTop(proxy)
            }) {
              Text(L10n.shared["card_list.back_to_top"])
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

        Color.clear
          .frame(width: 1, height: 1)
          .id(ScrollAnchor.bottom)
      }
      .onReceive(
        NotificationCenter.default.publisher(for: Notifications.ClipRecordListScrollToTop.name)
      ) { _ in
        logger.info("📜 Received clip record list scroll to top notification")
        scrollToTop(proxy)
      }
      .onChange(of: selectedClipSpace.id) { _, _ in
        logger.info("🧭 Space changed; reset selection and scroll to top (no animation)")
        Task { @MainActor in
          selectClipRecord(records.first)
          scrollToTopNoAnimation(proxy)
        }
      }
      .onChange(of: searchQuery) { _, _ in
        logger.info("🔍 Search query changed; reset selection and scroll to top (no animation)")
        Task { @MainActor in
          selectClipRecord(records.first)
          scrollToTopNoAnimation(proxy)
        }
      }
      .onShortcut("ArrowRight") {
        _ = selectNextClipRecord(proxy: proxy, isHorizontal: isHorizontal)
      }
      .onShortcut("ArrowLeft") {
        selectPreviousClipRecord(proxy: proxy, isHorizontal: isHorizontal)
      }
      .onShortcut("ArrowDown") {
        selectNextLineClipRecord(proxy: proxy, isHorizontal: isHorizontal)
      }
      .onShortcut("ArrowUp") {
        selectPreviousLineClipRecord(proxy: proxy, isHorizontal: isHorizontal)
      }
      .onShortcut("Space") { toggleDetailForSelectedClipRecord() }
      .onShortcut("Enter") { pasteSelectedClipRecord() }
      .onShortcut("Delete") {
        guard let selectedClipRecord = appState.selectedClipRecord else { return }
        deleteClipRecord(selectedClipRecord)
      }
    }

    /*
    if canOpenSelectedClipRecordActions {
      content.onShortcut("⌘Enter") { openActionsForSelectedClipRecord() }
    } else {
      content
    }
    */
    content
      .onAppear {
        selectClipRecord(records.first)
      }
  }

  private func scrollToTop(_ proxy: ScrollViewProxy, animated: Bool = true) {
    guard animated else {
      scrollToTopNoAnimation(proxy)
      return
    }

    withAnimation(.easeInOut(duration: 0.3)) {
      proxy.scrollTo(ScrollAnchor.top, anchor: .top)
    }
  }

  private func scrollToTopNoAnimation(_ proxy: ScrollViewProxy) {
    proxy.scrollTo(ScrollAnchor.top, anchor: .top)
  }

  private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool = true) {
    guard animated else {
      proxy.scrollTo(ScrollAnchor.bottom, anchor: .bottom)
      return
    }

    withAnimation(.easeInOut(duration: 0.3)) {
      proxy.scrollTo(ScrollAnchor.bottom, anchor: .bottom)
    }
  }

  private func selectPreviousClipRecord(proxy: ScrollViewProxy, isHorizontal: Bool) {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    let records = displayedRecords
    let currentIndex = records.firstIndex(where: { $0.id == selectedClipRecord.id }) ?? 0
    let previousIndex = currentIndex - 1
    let animated = shouldAnimateNavigationMovement
    if previousIndex < 0 {
      scrollToTop(proxy, animated: animated)
      return
    }
    let previousClipRecord = records[previousIndex]
    selectClipRecordForNavigation(previousClipRecord)
    handleCrossRowScrollIfNeeded(
      from: currentIndex, to: previousIndex, proxy: proxy, isHorizontal: isHorizontal,
      animated: animated)
  }

  private func selectNextClipRecord(proxy: ScrollViewProxy, isHorizontal: Bool) -> Bool {
    guard let selectedClipRecord = appState.selectedClipRecord else { return false }
    let records = displayedRecords
    let currentIndex = records.firstIndex(where: { $0.id == selectedClipRecord.id }) ?? 0
    let nextIndex = currentIndex + 1
    let animated = shouldAnimateNavigationMovement
    if nextIndex >= records.count {
      scrollToBottom(proxy, animated: animated)
      return false
    }
    let nextClipRecord = records[nextIndex]
    selectClipRecordForNavigation(nextClipRecord)
    handleCrossRowScrollIfNeeded(
      from: currentIndex, to: nextIndex, proxy: proxy, isHorizontal: isHorizontal,
      animated: animated)
    return true
  }

  private func selectPreviousLineClipRecord(proxy: ScrollViewProxy, isHorizontal: Bool) {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    let records = displayedRecords
    let currentIndex = records.firstIndex(where: { $0.id == selectedClipRecord.id }) ?? 0
    let columns = isHorizontal ? max(MainWindowManager.getHorizontalCardCount(), 1) : 1
    let previousIndex = currentIndex - columns
    let animated = shouldAnimateNavigationMovement
    if previousIndex < 0 {
      scrollToTop(proxy, animated: animated)
      return
    }
    let previousClipRecord = records[previousIndex]
    selectClipRecordForNavigation(previousClipRecord)
    // 上一行：首行贴顶，其余保持居中
    scrollToRecordIfNeeded(
      targetIndex: previousIndex, proxy: proxy, columns: columns, animated: animated)
  }

  private func selectNextLineClipRecord(proxy: ScrollViewProxy, isHorizontal: Bool) {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    let records = displayedRecords
    let currentIndex = records.firstIndex(where: { $0.id == selectedClipRecord.id }) ?? 0

    // 计算列数与行位置
    let columns = isHorizontal ? max(MainWindowManager.getHorizontalCardCount(), 1) : 1
    let totalRows = (records.count + columns - 1) / columns
    let currentRow = currentIndex / columns
    let lastRow = totalRows - 1
    let penultimateRow = max(lastRow - 1, 0)
    let animated = shouldAnimateNavigationMovement

    // 情况一：已经在最后一行，补齐到底部
    if currentRow >= lastRow {
      scrollToBottom(proxy, animated: animated)
      return
    }

    // 目标索引：同列下一行
    var targetIndex = currentIndex + columns

    // 情况二：在倒数第二行且下一行同位置不存在，则选择最后一个
    if currentRow == penultimateRow {
      if targetIndex >= records.count {
        targetIndex = records.count - 1
      }
    }

    // 其他情况：正常移动到下一行同列
    targetIndex = min(targetIndex, records.count - 1)

    guard records.indices.contains(targetIndex) else { return }
    let nextClipRecord = records[targetIndex]
    selectClipRecordForNavigation(nextClipRecord)
    // 跨行滚动：首末行贴边，其余保持居中
    handleCrossRowScrollIfNeeded(
      from: currentIndex, to: targetIndex, proxy: proxy, isHorizontal: isHorizontal,
      animated: animated)
  }

  private func pasteSelectedClipRecord() {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    Services.shared.pasteService.paste(selectedClipRecord)
  }

  private func openActionsForSelectedClipRecord() {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    Services.shared.actionsPanelManager.show(for: selectedClipRecord)
  }

  private func toggleDetailForSelectedClipRecord() {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    appState.toggleDetailPopover(for: selectedClipRecord)
  }

  private func deleteClipRecord(_ clipRecord: ClipRecord) {
    let records = displayedRecords
    let recordID = clipRecord.id
    var deleteMode: ClipRecordDeleteMode =
      selectedClipSpace.id == historyClipSpace.id ? .history : .permanent
    let isInSpace = clipRecord.space != nil
    let isHistorySpace = selectedClipSpace.id == historyClipSpace.id
    if isInSpace && isHistorySpace {
      deleteMode = .removeFromSpace
    }

    let targetRecordID = selectionTargetIDAfterDeletingRecord(id: recordID, in: records)
    Task { @MainActor in
      let didDelete = await Services.shared.clipRecordStorageService.deleteRecord(
        id: recordID,
        mode: deleteMode
      )
      guard didDelete else {
        return
      }
      updateSelectionAfterDeletingRecord(id: recordID, targetRecordID: targetRecordID)
    }
  }

  private func selectionTargetIDAfterDeletingRecord(
    id recordID: UUID,
    in records: [ClipRecord]
  ) -> UUID? {
    guard let currentIndex = records.firstIndex(where: { $0.id == recordID }) else {
      return nil
    }

    let targetIndex: Int?
    if currentIndex < records.count - 1 {
      targetIndex = currentIndex + 1
    } else {
      targetIndex = currentIndex > 0 ? currentIndex - 1 : nil
    }

    guard let targetIndex else {
      return nil
    }

    return records[targetIndex].id
  }

  private func updateSelectionAfterDeletingRecord(id recordID: UUID, targetRecordID: UUID?) {
    guard appState.selectedClipRecord?.id == recordID else {
      return
    }

    guard let targetRecordID else {
      appState.selectClipRecord(nil)
      return
    }

    appState.selectClipRecord(displayedRecords.first { $0.id == targetRecordID })
  }

  // MARK: - 跨行滚动辅助

  private func handleCrossRowScrollIfNeeded(
    from currentIndex: Int, to targetIndex: Int, proxy: ScrollViewProxy, isHorizontal: Bool,
    animated: Bool = true
  ) {
    guard currentIndex != targetIndex else { return }
    let columns = isHorizontal ? max(MainWindowManager.getHorizontalCardCount(), 1) : 1
    let currentRow = currentIndex / columns
    let targetRow = targetIndex / columns
    if currentRow != targetRow {
      logger.debug("🧭 Cross-row navigation detected; scrolling a bit")
      scrollToRecordIfNeeded(
        targetIndex: targetIndex, proxy: proxy, columns: columns, animated: animated)
    }
  }

  private func scrollToRecordIfNeeded(
    targetIndex: Int, proxy: ScrollViewProxy, columns: Int, animated: Bool = true
  ) {
    let records = displayedRecords
    guard records.indices.contains(targetIndex) else { return }
    if scrollToBoundaryIfNeeded(
      targetIndex: targetIndex, proxy: proxy, columns: columns, animated: animated)
    {
      return
    }

    let targetId = records[targetIndex].id
    guard animated else {
      proxy.scrollTo(targetId, anchor: .center)
      return
    }

    withAnimation(.easeInOut(duration: 0.2)) {
      proxy.scrollTo(targetId, anchor: .center)
    }
  }

  private func scrollToBoundaryIfNeeded(
    targetIndex: Int, proxy: ScrollViewProxy, columns: Int, animated: Bool = true
  ) -> Bool {
    let records = displayedRecords
    guard records.indices.contains(targetIndex) else { return false }

    if targetIndex < columns {
      scrollToTop(proxy, animated: animated)
      return true
    }

    let lastRow = (records.count - 1) / columns
    if targetIndex / columns >= lastRow {
      scrollToBottom(proxy, animated: animated)
      return true
    }

    return false
  }

  private var shouldAnimateNavigationMovement: Bool {
    !appState.isDetailPopoverPresented
  }

  private func selectClipRecordForNavigation(_ record: ClipRecord) {
    appState.selectClipRecord(
      record,
      movesDetailPopoverWithoutAnimation: appState.isDetailPopoverPresented
    )
  }
}

private struct CardView: View {
  let clipRecord: ClipRecord
  let onDelete: (ClipRecord) -> Void

  var body: some View {
    BasicCardView(clipRecord: clipRecord, onDelete: onDelete) {
      if clipRecord.type == .image {
        ImageCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .color {
        ColorCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .link {
        LinkCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .richText {
        RichTextCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .video {
        SingleVideoFileCardView(clipRecord: clipRecord)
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
  let onDelete: (ClipRecord) -> Void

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
        CardView(clipRecord: record, onDelete: onDelete)
      }
    }
    .padding(.horizontal, UISizes.CardMargin)
    .padding(.vertical, UISizes.CardMargin)
  }
}

private struct VerticalList: View {
  let records: [ClipRecord]
  let onDelete: (ClipRecord) -> Void

  var body: some View {
    LazyVStack(spacing: UISizes.CardMargin) {
      ForEach(records, id: \.id) { record in
        CardView(clipRecord: record, onDelete: onDelete)
      }
    }
    .padding(.horizontal, UISizes.CardMargin)
  }
}
