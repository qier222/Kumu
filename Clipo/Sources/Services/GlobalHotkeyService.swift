import Foundation
import KeyboardShortcuts
import Logging
import SwiftData

final class GlobalShortcutsService {
  private static let logger = Logger(label: "com.getclipo.global-shortcuts")

  init() {
    registerHandlers()
  }

  func registerHandlers() {
    unregister()

    // Activate Clipo
    KeyboardShortcuts.onKeyDown(for: .activateClipo) {
      Self.logger.info("⌨️ Activate Clipo shortcut triggered")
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
