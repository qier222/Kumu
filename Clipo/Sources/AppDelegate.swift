import AppKit
import Logging
import SwiftData
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
  private var window: NonactivatingPanel!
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

    appState.setupClipboardMonitor(modelContainer: modelContainer)

    createMainWindow()

    // 启动时自动打开设置页面
    // showPreferencesWindow(nil)
  }

  func createMainWindow() {
    let windowSize = CGSize(width: 254, height: 800)
    guard let screen = NSScreen.screens.first(where: { $0 != NSScreen.main }) ?? NSScreen.main
    else {
      logger.error("❌ 无法找到合适的屏幕")
      return
    }
    let screenRect = screen.frame
    let windowRect = NSRect(
      x: screenRect.maxX - windowSize.width - 20,
      y: (screenRect.height - windowSize.height) / 2 + screenRect.origin.y,
      width: windowSize.width,
      height: windowSize.height
    )

    if window == nil {
      window = NonactivatingPanel(
        contentRect: windowRect,
        styleMask: [.borderless, .utilityWindow, .nonactivatingPanel],
        backing: .buffered,
        defer: false
      )

      window.level = .floating
      window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
      window.isOpaque = false
      window.backgroundColor = .clear
      window.hasShadow = true
    } else {
      window.setFrame(windowRect, display: true)
    }

    guard let modelContainer = modelContainer else {
      logger.error("❌ ModelContainer 尚未初始化")
      return
    }

    guard let appState = appState else {
      logger.error("❌ AppState 尚未初始化")
      return
    }

    let rootView = MainWindow()
      .environment(appState)
      .environment(\.modelContext, ModelContext(modelContainer))

    window.contentView = NSHostingView(rootView: rootView)
    window.makeKeyAndOrderFront(nil)
  }

  @objc func movePanelToNextScreen(_ sender: Any?) {
    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法移动")
      return
    }

    let screens = NSScreen.screens
    guard !screens.isEmpty else {
      logger.error("❌ 未检测到可用屏幕")
      return
    }

    guard let currentScreen = window.screen ?? NSScreen.main,
      let currentIndex = screens.firstIndex(of: currentScreen)
    else {
      logger.error("❌ 无法识别当前屏幕")
      return
    }

    let nextIndex = (currentIndex + 1) % screens.count
    let targetScreen = screens[nextIndex]

    let windowSize = window.frame.size
    let targetScreenFrame = targetScreen.frame

    // 贴右侧 20pt，保持当前 Y（若越界则钳制）
    let desiredY = min(
      max(window.frame.origin.y, targetScreenFrame.minY),
      targetScreenFrame.maxY - windowSize.height
    )

    let targetFrame = NSRect(
      x: targetScreenFrame.maxX - windowSize.width - 20,
      y: desiredY,
      width: windowSize.width,
      height: windowSize.height
    )

    logger.info("🔀 移动面板至第\(nextIndex + 1) 块屏幕: \(targetFrame.debugDescription)")
    window.setFrame(targetFrame, display: true, animate: true)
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
