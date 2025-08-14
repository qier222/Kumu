import AppKit
import Logging
import SwiftData
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
  private var preferencesWindow: NSWindow?
  private let logger = Logger(label: "com.getclipo.app-delegate")
  var modelContainer: ModelContainer?
  var appState: AppState?
  private var menuBarService: MenuBarService?

  func applicationDidFinishLaunching(_: Notification) {
    logger.info("🚀 Clipo 应用已启动")

    guard let modelContainer = modelContainer else {
      logger.error("❌ ModelContainer 尚未初始化")
      return
    }

    guard let appState = appState else {
      logger.error("❌ AppState 尚未初始化")
      return
    }

    // 开始监听剪贴板
    appState.setupClipboardMonitor(modelContainer: modelContainer)

    // 创建主面板，但不显示
    appState.mainWindowManager.createIfNeeded(modelContainer: modelContainer, appState: appState)

    // 注册 Cmd+Shift+V 全局/本地快捷键用于 Toggle 主面板
    GlobalHotkeyService.registerToggleHotkey {
      appState.mainWindowManager.toggle()
    }

    // 安装主面板的点击外部监控（包含全局与本地），确保切到偏好设置等窗口时隐藏主面板
    appState.mainWindowClickOutsideMonitor.start(appState: appState)

    // 安装菜单栏图标与菜单
    self.menuBarService = MenuBarService(appState: appState, modelContainer: modelContainer)
  }

  func applicationWillTerminate(_ notification: Notification) {
    appState?.mainWindowClickOutsideMonitor.stop()
  }
}
