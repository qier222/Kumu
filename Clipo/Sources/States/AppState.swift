import AppKit
import Logging
import SwiftData
import SwiftUI

@Observable
class AppState {
  private let logger = Logger(label: "com.getclipo.app-state")

  // Space
  var selectedClipSpace: ClipSpace? = historyClipSpace

  func selectClipSpace(_ space: ClipSpace?) {
    selectedClipSpace = space
    if let space = space {
      logger.info("📁 切换到 ClipSpace: \(space.name)")
    } else {
      logger.info("📋 切换到剪贴板（默认空间）")
    }
  }

  var selectedClipSpaceName: String {
    return selectedClipSpace?.name ?? "History"
  }

  // Search
  var searchQuery = ""
  var isSearchFocused = false
}
