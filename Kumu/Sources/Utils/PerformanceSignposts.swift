import Foundation
import os

enum MainWindowPerformanceSignposts {
  static let signposter = OSSignposter(
    subsystem: Constants.bundleIdentifier,
    category: "kumu.main-window-performance"
  )
}
