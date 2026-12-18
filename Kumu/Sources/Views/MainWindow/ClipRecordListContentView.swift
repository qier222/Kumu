import Defaults
import Logging
import SwiftData
import SwiftUI

enum ClipRecordListQueryBuilder {
  static let defaultPageSize = 150

  static func makeFetchDescriptor(
    selectedSpaceID: UUID,
    historySpaceID: UUID = historyClipSpace.id,
    searchQuery: String,
    fetchLimit: Int
  ) -> FetchDescriptor<ClipRecord> {
    let effectiveLimit = max(fetchLimit, 1) + 1
    var descriptor: FetchDescriptor<ClipRecord>

    if !searchQuery.isEmpty {
      let matchesText = #Predicate<ClipRecord> { record in
        record.text?.localizedStandardContains(searchQuery) == true
      }
      let matchesLinkTitle = #Predicate<ClipRecord> { record in
        record.linkTitle?.localizedStandardContains(searchQuery) == true
      }
      let matchesSourceApp = #Predicate<ClipRecord> { record in
        record.sourceApp?.localizedStandardContains(searchQuery) == true
      }
      let matchesSearch = #Predicate<ClipRecord> { record in
        matchesText.evaluate(record)
          || matchesLinkTitle.evaluate(record)
          || matchesSourceApp.evaluate(record)
      }

      if selectedSpaceID == historySpaceID {
        let isVisibleInHistory = #Predicate<ClipRecord> { record in
          (record.hiddenInHistory ?? false) == false
        }
        descriptor = FetchDescriptor<ClipRecord>(
          predicate: #Predicate<ClipRecord> { record in
            isVisibleInHistory.evaluate(record) && matchesSearch.evaluate(record)
          },
          sortBy: [SortDescriptor(\ClipRecord.lastPasteAt, order: .reverse)]
        )
      } else {
        let isInSelectedSpace = #Predicate<ClipRecord> { record in
          record.space?.id == selectedSpaceID
        }
        descriptor = FetchDescriptor<ClipRecord>(
          predicate: #Predicate<ClipRecord> { record in
            isInSelectedSpace.evaluate(record) && matchesSearch.evaluate(record)
          },
          sortBy: [SortDescriptor(\ClipRecord.lastPasteAt, order: .reverse)]
        )
      }
    } else if selectedSpaceID != historySpaceID {
      descriptor = FetchDescriptor<ClipRecord>(
        predicate: #Predicate<ClipRecord> { record in
          record.space?.id == selectedSpaceID
        },
        sortBy: [
          SortDescriptor(\ClipRecord.spaceAddedAt, order: .reverse),
          SortDescriptor(\ClipRecord.lastPasteAt, order: .reverse),
          SortDescriptor(\ClipRecord.createdAt, order: .reverse),
        ]
      )
    } else {
      descriptor = FetchDescriptor<ClipRecord>(
        predicate: #Predicate<ClipRecord> { record in
          (record.hiddenInHistory ?? false) == false
        },
        sortBy: [SortDescriptor(\ClipRecord.lastPasteAt, order: .reverse)]
      )
    }

    descriptor.fetchLimit = effectiveLimit
    return descriptor
  }
}

struct ClipRecordListContentView: View {
  @Environment(AppState.self) private var appState
  @ObservedObject private var l10n = L10n.shared
  @State private var loadedLimit = ClipRecordListQueryBuilder.defaultPageSize

  var body: some View {
    ContentView(
      selectedClipSpace: appState.selectedClipSpace,
      searchQuery: appState.searchQuery,
      fetchLimit: loadedLimit,
      selectClipRecord: { record in
        appState.selectClipRecord(record)
      },
      onLoadMore: {
        loadedLimit += ClipRecordListQueryBuilder.defaultPageSize
      },
      appState: appState
    )
    .onChange(of: appState.selectedClipSpace.id) { _, _ in
      loadedLimit = ClipRecordListQueryBuilder.defaultPageSize
    }
    .onChange(of: appState.searchQuery) { _, _ in
      loadedLimit = ClipRecordListQueryBuilder.defaultPageSize
    }
  }
}

private struct ContentView: View {
  @ObservedObject private var l10n = L10n.shared
  let selectedClipSpace: ClipSpace
  let searchQuery: String
  let fetchLimit: Int
  let selectClipRecord: (ClipRecord?) -> Void
  let onLoadMore: () -> Void
  let appState: AppState
  @Query private var records: [ClipRecord]
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge
  @State private var scrollCommand: AppKitClipRecordListScrollCommand?
  private let logger = Logger(label: Constants.loggerLabel("scroll"))

  init(
    selectedClipSpace: ClipSpace,
    searchQuery: String,
    fetchLimit: Int,
    selectClipRecord: @escaping (ClipRecord?) -> Void,
    onLoadMore: @escaping () -> Void,
    appState: AppState,
  ) {
    self.selectedClipSpace = selectedClipSpace
    self.searchQuery = searchQuery
    self.fetchLimit = max(fetchLimit, 1)
    self.selectClipRecord = selectClipRecord
    self.onLoadMore = onLoadMore
    self.appState = appState

    let descriptor = ClipRecordListQueryBuilder.makeFetchDescriptor(
      selectedSpaceID: selectedClipSpace.id,
      searchQuery: searchQuery,
      fetchLimit: self.fetchLimit
    )
    _records = Query(descriptor)
  }

  private var hasMoreRecords: Bool {
    records.count > fetchLimit
  }

  private var displayedRecords: [ClipRecord] {
    hasMoreRecords ? Array(records.prefix(fetchLimit)) : records
  }

  var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom
    let records = displayedRecords
    let selectedClipRecordID = appState.selectedClipRecord?.id
    let detailPopoverClipRecordID = appState.detailPopoverClipRecordID
    let actionsPopoverClipRecordID = appState.actionsPopoverClipRecordID
    // 动作面板功能尚未完成，暂时关闭选中卡片的快捷键入口。
    /*
    let canOpenSelectedClipRecordActions =
      selectedClipRecord.map { ClipRecordActionResolver.hasActions(for: $0) } ?? false
    */
    let emptyMessage: String? =
      records.isEmpty
      ? (
        searchQuery.isEmpty
          ? String(format: L10n.shared["card_list.space_is_empty"], selectedClipSpace.name)
          : L10n.shared["card_list.no_results_found"]
      )
      : nil

    let content =
      AppKitClipRecordListView(
        records: records,
        isHorizontal: isHorizontal,
        emptyMessage: emptyMessage,
        showsBackToTopButton: records.count >= 15,
        backToTopTitle: L10n.shared["card_list.back_to_top"],
        localizationIdentifier: l10n.effectiveLanguage,
        scrollCommand: scrollCommand,
        selectedClipRecordID: selectedClipRecordID,
        detailPopoverClipRecordID: detailPopoverClipRecordID,
        actionsPopoverClipRecordID: actionsPopoverClipRecordID,
        onBackToTop: {
          scrollToTop()
        },
        onNearEnd: {
          if hasMoreRecords {
            onLoadMore()
          }
        },
        onDelete: { record in
          deleteClipRecord(record)
        }
      )
      .onReceive(
        NotificationCenter.default.publisher(for: Notifications.ClipRecordListScrollToTop.name)
      ) { _ in
        logger.info("📜 Received clip record list scroll to top notification")
        scrollToTop()
      }
      .onChange(of: selectedClipSpace.id) { _, _ in
        logger.info("🧭 Space changed; reset selection and scroll to top (no animation)")
        Task { @MainActor in
          selectClipRecord(records.first)
          scrollToTopNoAnimation()
        }
      }
      .onChange(of: searchQuery) { _, _ in
        logger.info("🔍 Search query changed; reset selection and scroll to top (no animation)")
        Task { @MainActor in
          selectClipRecord(records.first)
          scrollToTopNoAnimation()
        }
      }
      .onShortcut("ArrowRight") {
        _ = selectNextClipRecord(isHorizontal: isHorizontal)
      }
      .onShortcut("ArrowLeft") {
        selectPreviousClipRecord(isHorizontal: isHorizontal)
      }
      .onShortcut("ArrowDown") {
        selectNextLineClipRecord(isHorizontal: isHorizontal)
      }
      .onShortcut("ArrowUp") {
        selectPreviousLineClipRecord(isHorizontal: isHorizontal)
      }
      .onShortcut("Space") { toggleDetailForSelectedClipRecord() }
      .onShortcut("Enter") { pasteSelectedClipRecord() }
      .onShortcut("Delete") {
        guard let selectedClipRecord = appState.selectedClipRecord else { return }
        deleteClipRecord(selectedClipRecord)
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

  private func scrollToTop(animated: Bool = true) {
    scrollCommand = AppKitClipRecordListScrollCommand(target: .top, animated: animated)
  }

  private func scrollToTopNoAnimation() {
    scrollToTop(animated: false)
  }

  private func scrollToBottom(animated: Bool = true) {
    scrollCommand = AppKitClipRecordListScrollCommand(target: .bottom, animated: animated)
  }

  private func selectPreviousClipRecord(isHorizontal: Bool) {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    let records = displayedRecords
    let currentIndex = records.firstIndex(where: { $0.id == selectedClipRecord.id }) ?? 0
    let previousIndex = currentIndex - 1
    let animated = shouldAnimateNavigationMovement
    if previousIndex < 0 {
      scrollToTop(animated: animated)
      return
    }
    let previousClipRecord = records[previousIndex]
    selectClipRecordForNavigation(previousClipRecord)
    handleCrossRowScrollIfNeeded(
      from: currentIndex, to: previousIndex, isHorizontal: isHorizontal,
      animated: animated)
  }

  private func selectNextClipRecord(isHorizontal: Bool) -> Bool {
    guard let selectedClipRecord = appState.selectedClipRecord else { return false }
    let records = displayedRecords
    let currentIndex = records.firstIndex(where: { $0.id == selectedClipRecord.id }) ?? 0
    let nextIndex = currentIndex + 1
    let animated = shouldAnimateNavigationMovement
    if nextIndex >= records.count {
      if hasMoreRecords {
        onLoadMore()
      }
      scrollToBottom(animated: animated)
      return false
    }
    if hasMoreRecords && nextIndex >= records.count - 12 {
      onLoadMore()
    }
    let nextClipRecord = records[nextIndex]
    selectClipRecordForNavigation(nextClipRecord)
    handleCrossRowScrollIfNeeded(
      from: currentIndex, to: nextIndex, isHorizontal: isHorizontal,
      animated: animated)
    return true
  }

  private func selectPreviousLineClipRecord(isHorizontal: Bool) {
    guard let selectedClipRecord = appState.selectedClipRecord else { return }
    let records = displayedRecords
    let currentIndex = records.firstIndex(where: { $0.id == selectedClipRecord.id }) ?? 0
    let columns = isHorizontal ? max(MainWindowManager.getHorizontalCardCount(), 1) : 1
    let previousIndex = currentIndex - columns
    let animated = shouldAnimateNavigationMovement
    if previousIndex < 0 {
      scrollToTop(animated: animated)
      return
    }
    let previousClipRecord = records[previousIndex]
    selectClipRecordForNavigation(previousClipRecord)
    // 上一行：首行贴顶，其余保持居中
    scrollToRecordIfNeeded(
      targetIndex: previousIndex, columns: columns, animated: animated)
  }

  private func selectNextLineClipRecord(isHorizontal: Bool) {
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
      if hasMoreRecords {
        onLoadMore()
      }
      scrollToBottom(animated: animated)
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
    if hasMoreRecords && targetIndex >= records.count - max(columns * 3, 12) {
      onLoadMore()
    }
    let nextClipRecord = records[targetIndex]
    selectClipRecordForNavigation(nextClipRecord)
    // 跨行滚动：首末行贴边，其余保持居中
    handleCrossRowScrollIfNeeded(
      from: currentIndex, to: targetIndex, isHorizontal: isHorizontal,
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
    from currentIndex: Int, to targetIndex: Int, isHorizontal: Bool,
    animated: Bool = true
  ) {
    guard currentIndex != targetIndex else { return }
    let columns = isHorizontal ? max(MainWindowManager.getHorizontalCardCount(), 1) : 1
    let currentRow = currentIndex / columns
    let targetRow = targetIndex / columns
    if currentRow != targetRow {
      logger.debug("🧭 Cross-row navigation detected; scrolling a bit")
      scrollToRecordIfNeeded(
        targetIndex: targetIndex, columns: columns, animated: animated)
    }
  }

  private func scrollToRecordIfNeeded(
    targetIndex: Int, columns: Int, animated: Bool = true
  ) {
    let records = displayedRecords
    guard records.indices.contains(targetIndex) else { return }
    if scrollToBoundaryIfNeeded(
      targetIndex: targetIndex, columns: columns, animated: animated)
    {
      return
    }

    let targetId = records[targetIndex].id
    scrollCommand = AppKitClipRecordListScrollCommand(target: .record(targetId), animated: animated)
  }

  private func scrollToBoundaryIfNeeded(
    targetIndex: Int, columns: Int, animated: Bool = true
  ) -> Bool {
    let records = displayedRecords
    guard records.indices.contains(targetIndex) else { return false }

    if targetIndex < columns {
      scrollToTop(animated: animated)
      return true
    }

    let lastRow = (records.count - 1) / columns
    if targetIndex / columns >= lastRow {
      scrollToBottom(animated: animated)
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
