import AppKit
import KeyboardShortcuts
import Logging
import SwiftData
import SwiftUI

@Observable
final class AppState {
  private let logger = Logger(label: Constants.loggerLabel("app-state"))

  // ClipRecord
  var selectedClipRecord: ClipRecord?
  var draggingClipRecordID: UUID?
  var draggingClipRecordStartedAt: Date?
  func selectClipRecord(_ record: ClipRecord?) {
    selectedClipRecord = record
  }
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

  // Space
  var selectedClipSpace: ClipSpace = historyClipSpace
  func selectClipSpace(_ space: ClipSpace) {
    selectedClipSpace = space
    exitSearchMode()
  }

  // Search
  var searchQuery = ""
  var isSearchExpanded = false
  var selectedPreferenceTab: PreferenceTab = .general
  func exitSearchMode() {
    searchQuery = ""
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
