import AppKit
import Logging
import SwiftData
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
  private var preferencesWindow: NSWindow?
  private let logger = Logger(label: "clipo.app.delegate")
  var modelContainer: ModelContainer?
  var appState: AppState?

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
      var manager = appState.mainWindowManager
      manager.toggle(animated: true)
      appState.mainWindowManager = manager
    }
  }

  @objc func showPreferencesWindow(_ sender: Any?) {
    if preferencesWindow == nil {
      let view = PreferencesWindow()
        .environment(appState)
        .modelContainer(for: [ClipRecord.self, FilteredApp.self])

      preferencesWindow = NSWindow(
        contentRect: NSMakeRect(0, 0, 600, 450),
        styleMask: [
          .titled, .closable, .miniaturizable, .fullSizeContentView, .unifiedTitleAndToolbar,
        ],
        backing: .buffered,
        defer: false
      )
      preferencesWindow?.isReleasedWhenClosed = false
      preferencesWindow?.center()
      preferencesWindow?.titleVisibility = .hidden
      preferencesWindow?.titlebarAppearsTransparent = true
      preferencesWindow?.isMovableByWindowBackground = true
      preferencesWindow?.title = ""
      preferencesWindow?.contentView = NSHostingView(rootView: view)
    }

    preferencesWindow?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
}
