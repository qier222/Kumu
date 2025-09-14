import AppKit
import Logging
import SwiftData
import SwiftUI

@Observable
class AppState {
  private let logger = Logger(label: "com.getclipo.app-state")

  // Space
  var selectedClipSpace: ClipSpace = historyClipSpace
  func selectClipSpace(_ space: ClipSpace) {
    selectedClipSpace = space
    searchQuery = ""
  }

  // Search
  var searchQuery = ""
  var isSearchExpanded = false
  func exitSearchMode() {
    searchQuery = ""
    let lostFocusMessage = Notifications.SearchBoxLostFocus()
    NotificationCenter.default.post(lostFocusMessage, subject: nil)
  }
}
