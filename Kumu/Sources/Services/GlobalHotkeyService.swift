import Foundation
import KeyboardShortcuts
import Logging
import SwiftData

final class GlobalShortcutsService {
  private static let logger = Logger(label: Constants.loggerLabel("global-shortcuts"))

  init() {
    registerHandlers()
  }

  func registerHandlers() {
    unregister()

    // Activate Kumu
    KeyboardShortcuts.onKeyDown(for: .activateApp) {
      Self.logger.info("⌨️ Activate \(Constants.appName) shortcut triggered")
      Task { @MainActor in
        let manager = Services.shared.mainWindowManager
        if manager.isMainWindowVisible {
          manager.hide()
        } else {
          manager.show()
        }
      }
    }
  }

  func unregister() {
    KeyboardShortcuts.removeAllHandlers()
    Self.logger.info("🧹 All keyboard shortcut handlers removed")
  }
}
