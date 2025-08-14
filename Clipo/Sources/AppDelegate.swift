import AppKit
import Logging
import SwiftData
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
  private let logger = Logger(label: "com.getclipo.app-delegate")
  var modelContainer: ModelContainer?

  func applicationDidFinishLaunching(_: Notification) {
    logger.info("🚀 Clipo 应用已启动")

    // 创建主面板，但不显示
    Services.shared.mainWindowManager.createIfNeeded()
  }

  func applicationWillTerminate(_ notification: Notification) {
    Services.shared.clipboardMonitor.stopMonitoring()
    Services.shared.globalHotkeyService.unregister()
    Services.shared.clickOutsideMonitor.stop()
  }
}
