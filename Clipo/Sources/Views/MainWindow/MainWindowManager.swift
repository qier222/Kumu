import AppKit
import Logging
import SwiftData
import SwiftUI

struct MainWindowManager {
  private let logger = Logger(label: "clipo.main-window.manager")

  private(set) var window: NonactivatingPanel?

  private let edgeMargin: CGFloat = 4

  @AppStorage(Preferences.panelDockEdge) var panelDockEdge: PanelDockEdge

  private func getWindowRect(on screen: NSScreen) -> NSRect {
    let visible = screen.visibleFrame
    let edge = panelDockEdge
    if edge == .left {
      return NSRect(
        x: visible.minX + edgeMargin, y: visible.minY + edgeMargin,
        width: UISizes.VerticalMainWindowWidth,
        height: visible.height - edgeMargin)
    } else if edge == .right {
      return NSRect(
        x: visible.maxX - UISizes.VerticalMainWindowWidth - edgeMargin,
        y: visible.minY + edgeMargin,
        width: UISizes.VerticalMainWindowWidth,
        height: visible.height - edgeMargin)
    } else if edge == .top {
      return NSRect(
        x: screen.frame.minX + edgeMargin,
        y: visible.maxY - UISizes.HorizontalMainWindowHeight - edgeMargin,
        width: screen.frame.width - edgeMargin * 2,
        height: UISizes.HorizontalMainWindowHeight
      )
    } else {
      return NSRect(
        x: screen.frame.minX + edgeMargin,
        y: screen.frame.minY + edgeMargin,
        width: screen.frame.width - edgeMargin * 2,
        height: UISizes.HorizontalMainWindowHeight
      )
    }
  }

  mutating func createIfNeeded(modelContainer: ModelContainer, appState: AppState) {
    let screens = NSScreen.screens
    guard
      let screen =
        (screens.first(where: { $0.localizedName.localizedCaseInsensitiveContains("DELL") })
          ?? screens.first(where: { $0 != NSScreen.main }))
    else {
      logger.error("❌ 无法找到合适的屏幕")
      return
    }

    logger.info("🖥️ 目标屏幕: \(screen.localizedName)")
    let windowRect = getWindowRect(on: screen)

    if window == nil {
      let panel = NonactivatingPanel(
        contentRect: windowRect,
        styleMask: [.borderless, .utilityWindow, .nonactivatingPanel],
        backing: .buffered,
        defer: false
      )

      panel.level = .statusBar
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

  func updateWindowFrameForDockEdgeChange() {
    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法更新窗口尺寸")
      return
    }

    let screen = window.screen ?? NSScreen.main
    guard let targetScreen = screen else {
      logger.error("❌ 无法定位屏幕，放弃更新窗口尺寸")
      return
    }

    let newRect = getWindowRect(on: targetScreen)
    logger.info("🔁 停靠方向变化，更新窗口尺寸: \(newRect.debugDescription)")
    window.setFrame(newRect, display: true, animate: true)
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
        ?? (targetScreenFrame.midY - UISizes.HorizontalMainWindowHeight / 2)
      return min(
        max(y, targetScreenFrame.minY), targetScreenFrame.maxY - UISizes.HorizontalMainWindowHeight)
    }()

    let targetFrame = NSRect(
      x: targetScreenFrame.maxX - UISizes.VerticalMainWindowWidth - edgeMargin,
      y: desiredY,
      width: UISizes.VerticalMainWindowWidth,
      height: UISizes.HorizontalMainWindowHeight
    )

    if let window = self.window {
      logger.info("🔀 移动面板至屏幕: \(targetFrame.debugDescription)")
      window.setFrame(targetFrame, display: true, animate: animated)
    } else {
      logger.warning("⚠️ 主面板未初始化，无法移动")
    }
  }
}
