import AppKit
import KeyboardShortcuts
import SwiftData
import SwiftUI

@Observable
final class AppState {
  static let clipRecordDragFallbackMaxAge: TimeInterval = 10
  static let clipRecordDragCleanupDelay: Duration = .seconds(11)

  // 剪贴记录
  var selectedClipRecord: ClipRecord?
  func selectClipRecord(_ record: ClipRecord?, movesDetailPopoverWithoutAnimation: Bool = false) {
    if movesDetailPopoverWithoutAnimation && detailPopoverClipRecordID != nil {
      var transaction = Transaction(animation: nil)
      transaction.disablesAnimations = true
      withTransaction(transaction) {
        updateSelectedClipRecord(record)
      }
    } else {
      updateSelectedClipRecord(record)
    }
  }

  private func updateSelectedClipRecord(_ record: ClipRecord?) {
    selectedClipRecord = record

    guard let record else {
      hideDetailPopover()
      return
    }

    if detailPopoverClipRecordID != nil {
      detailPopoverClipRecordID = record.id
    }
  }

  // 拖拽
  var draggingClipRecordID: UUID?
  var draggingClipRecordStartedAt: Date?
  func beginDraggingClipRecord(id: UUID, startedAt: Date = .now) {
    draggingClipRecordID = id
    draggingClipRecordStartedAt = startedAt
  }
  func currentDraggingClipRecordID(maxAge: TimeInterval) -> UUID? {
    guard
      let draggingClipRecordID,
      let draggingClipRecordStartedAt,
      Date().timeIntervalSince(draggingClipRecordStartedAt) <= maxAge
    else {
      return nil
    }
    return draggingClipRecordID
  }
  func clearDraggingClipRecord() {
    draggingClipRecordID = nil
    draggingClipRecordStartedAt = nil
  }

  // 操作弹出层
  var actionsPopoverClipRecordID: UUID?
  func showActionsPopover(for record: ClipRecord) {
    selectedClipRecord = record
    hideDetailPopover()
    actionsPopoverClipRecordID = record.id
  }
  func hideActionsPopover() {
    actionsPopoverClipRecordID = nil
  }

  // 详情弹出层
  var detailPopoverClipRecordID: UUID?
  var isDetailPopoverPresented: Bool {
    detailPopoverClipRecordID != nil
  }
  func showDetailPopover(for record: ClipRecord) {
    selectedClipRecord = record
    hideActionsPopover()
    detailPopoverClipRecordID = record.id
  }
  func hideDetailPopover() {
    detailPopoverClipRecordID = nil
  }
  func toggleDetailPopover(for record: ClipRecord) {
    if detailPopoverClipRecordID != nil {
      hideDetailPopover()
    } else {
      showDetailPopover(for: record)
    }
  }

  // 空间
  var selectedClipSpace: ClipSpace = historyClipSpace
  func selectClipSpace(_ space: ClipSpace) {
    selectedClipSpace = space
    exitSearchMode()
  }

  // 持久化回退提示
  var isUsingInMemoryFallbackStore = false
  var isInMemoryFallbackBannerDismissed = false
  var shouldShowInMemoryFallbackBanner: Bool {
    isUsingInMemoryFallbackStore && !isInMemoryFallbackBannerDismissed
  }
  func dismissInMemoryFallbackBanner() {
    isInMemoryFallbackBannerDismissed = true
  }

  // 轻提示
  var toastMessage: String?
  @ObservationIgnored private var toastDismissTask: Task<Void, Never>?

  deinit {
    toastDismissTask?.cancel()
  }

  @MainActor
  func showToast(_ message: String, duration: Duration = .seconds(2.8)) {
    toastDismissTask?.cancel()
    toastMessage = message

    toastDismissTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: duration)
      guard let self, !Task.isCancelled else { return }
      self.toastMessage = nil
      self.toastDismissTask = nil
    }
  }

  @MainActor
  func dismissToast() {
    toastDismissTask?.cancel()
    toastDismissTask = nil
    toastMessage = nil
  }

  // 搜索
  var searchQuery = ""
  private(set) var searchResetRevision = 0
  var isSearchExpanded = false
  var selectedPreferenceTab: PreferenceTab = .general
  func exitSearchMode() {
    searchQuery = ""
    searchResetRevision += 1
    isSearchExpanded = false
    let lostFocusMessage = Notifications.SearchBoxLostFocus()
    NotificationCenter.default.post(lostFocusMessage, subject: nil)
  }
  func enterSearchMode() {
    let requestFocus = Notifications.SearchBoxRequestFocus()
    NotificationCenter.default.post(requestFocus, subject: nil)
  }
  func selectPreferenceTab(_ tab: PreferenceTab) {
    selectedPreferenceTab = tab
  }
}
