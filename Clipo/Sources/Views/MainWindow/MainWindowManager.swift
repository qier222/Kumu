import AppKit
import Logging
import SwiftData
import SwiftUI

struct MainWindowManager {
  private let logger = Logger(label: "clipo.main-window.manager")

  private(set) var window: NonactivatingPanel?

  private let windowSize = CGSize(width: 254, height: 800)
  private let rightMargin: CGFloat = 20

  @AppStorage(Preferences.panelDockEdge) var panelDockEdge: PanelDockEdge

  private func defaultFrame(on screen: NSScreen) -> NSRect {
    let screenRect = screen.frame
    return NSRect(
      x: screenRect.maxX - windowSize.width - rightMargin,
      y: (screenRect.height - windowSize.height) / 2 + screenRect.origin.y,
      width: windowSize.width,
      height: windowSize.height
    )
  }

  mutating func createIfNeeded(modelContainer: ModelContainer, appState: AppState) {
    guard let screen = NSScreen.screens.first(where: { $0 != NSScreen.main }) ?? NSScreen.main
    else {
      logger.error("❌ 无法找到合适的屏幕")
      return
    }

    let windowRect = defaultFrame(on: screen)

    if window == nil {
      let panel = NonactivatingPanel(
        contentRect: windowRect,
        styleMask: [.borderless, .utilityWindow, .nonactivatingPanel],
        backing: .buffered,
        defer: false
      )

      panel.level = .floating
      panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
      panel.isOpaque = false
      panel.backgroundColor = .clear
      panel.hasShadow = true
      window = panel
    } else {
      window?.setFrame(windowRect, display: true)
    }

    let rootView = MainWindow()
      .environment(appState)
      .environment(\.modelContext, ModelContext(modelContainer))

    window?.contentView = NSHostingView(rootView: rootView)
    logger.info("🪟 主面板已创建/更新")
  }

  mutating func show(animated: Bool = false) {
    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法显示")
      return
    }

    if animated {
      window.alphaValue = 0
      window.makeKeyAndOrderFront(nil)
      NSAnimationContext.runAnimationGroup { ctx in
        ctx.duration = 0.18
        window.animator().alphaValue = 1
      }
    } else {
      window.makeKeyAndOrderFront(nil)
    }

    logger.info("👁️ 已显示主面板")
  }

  mutating func hide(animated: Bool = false) {
    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法隐藏")
      return
    }

    if animated {
      NSAnimationContext.runAnimationGroup(
        { ctx in
          ctx.duration = 0.18
          window.animator().alphaValue = 0
        },
        completionHandler: {
          window.orderOut(nil)
          window.alphaValue = 1
        })
    } else {
      window.orderOut(nil)
    }

    logger.info("🙈 已隐藏主面板")
  }

  mutating func toggle(animated: Bool = false) {
    if window?.isVisible == true {
      hide(animated: animated)
    } else {
      show(animated: animated)
    }
  }

  mutating func moveToNextScreen() {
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
    move(to: targetScreen, keepYFrom: window, animated: true)
  }

  mutating func move(
    to targetScreen: NSScreen, keepYFrom referenceWindow: NSWindow? = nil, animated: Bool = true
  ) {
    let targetScreenFrame = targetScreen.frame
    let desiredY: CGFloat = {
      let y =
        referenceWindow?.frame.origin.y
        ?? (targetScreenFrame.midY - windowSize.height / 2)
      return min(max(y, targetScreenFrame.minY), targetScreenFrame.maxY - windowSize.height)
    }()

    let targetFrame = NSRect(
      x: targetScreenFrame.maxX - windowSize.width - rightMargin,
      y: desiredY,
      width: windowSize.width,
      height: windowSize.height
    )

    if let window = self.window {
      logger.info("🔀 移动面板至屏幕: \(targetFrame.debugDescription)")
      window.setFrame(targetFrame, display: true, animate: animated)
    } else {
      logger.warning("⚠️ 主面板未初始化，无法移动")
    }
  }

  mutating func setY(_ y: CGFloat, on screen: NSScreen? = nil, animated: Bool = true) {
    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法设置位置")
      return
    }

    let screen = screen ?? (window.screen ?? NSScreen.main)
    guard let screen = screen else { return }

    let frame = NSRect(
      x: screen.frame.maxX - windowSize.width - rightMargin,
      y: min(max(y, screen.frame.minY), screen.frame.maxY - windowSize.height),
      width: windowSize.width,
      height: windowSize.height
    )

    window.setFrame(frame, display: true, animate: animated)
    logger.info("📍 设置面板位置: \(frame.debugDescription)")
  }
}
