import AppKit
import Logging
import QuartzCore
import SwiftData
import SwiftUI

struct MainWindowManager {
  private let logger = Logger(label: "clipo.main-window.manager")

  private(set) var window: NonactivatingPanel?
  private var contentContainer: NSView?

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

  private func getOffscreenRect(for visibleRect: NSRect, on screen: NSScreen) -> NSRect {
    let edge = panelDockEdge
    if edge == .left {
      return NSRect(
        x: screen.frame.minX - visibleRect.width - edgeMargin,
        y: visibleRect.origin.y,
        width: visibleRect.width,
        height: visibleRect.height
      )
    } else if edge == .right {
      return NSRect(
        x: screen.frame.maxX + edgeMargin,
        y: visibleRect.origin.y,
        width: visibleRect.width,
        height: visibleRect.height
      )
    } else if edge == .top {
      return NSRect(
        x: visibleRect.origin.x,
        y: screen.frame.maxY + edgeMargin,
        width: visibleRect.width,
        height: visibleRect.height
      )
    } else {  // .bottom
      return NSRect(
        x: visibleRect.origin.x,
        y: screen.frame.minY - visibleRect.height - edgeMargin,
        width: visibleRect.width,
        height: visibleRect.height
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

    if let panel = window {
      let container = NSView(frame: NSRect(origin: .zero, size: windowRect.size))
      container.wantsLayer = true
      container.layer?.masksToBounds = true
      container.autoresizingMask = [.width, .height]

      let hosting = NSHostingView(rootView: rootView)
      hosting.frame = container.bounds
      hosting.autoresizingMask = [.width, .height]

      container.addSubview(hosting)
      panel.contentView = container
      contentContainer = container
    }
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

    let screen = window.screen ?? NSScreen.main
    let targetScreen = screen ?? NSScreen.screens.first
    let visibleRect = targetScreen.map { getWindowRect(on: $0) }

    if let visibleRect { window.setFrame(visibleRect, display: true) }
    window.orderFront(nil)

    if animated, let container = contentContainer, let content = container.subviews.first {
      container.layoutSubtreeIfNeeded()
      content.wantsLayer = true
      guard let layer = content.layer else {
        logger.warning("⚠️ 无法获取内容图层")
        return
      }

      let bounds = container.bounds
      let origin = CGPoint(x: bounds.minX, y: bounds.minY)
      let startPosition: CGPoint = {
        switch panelDockEdge {
        case .left: return CGPoint(x: origin.x - bounds.width, y: origin.y)
        case .right: return CGPoint(x: origin.x + bounds.width, y: origin.y)
        case .top: return CGPoint(x: origin.x, y: origin.y + bounds.height)
        case .bottom: return CGPoint(x: origin.x, y: origin.y - bounds.height)
        }
      }()

      let endPosition = origin

      layer.position = endPosition
      layer.opacity = 1

      let positionAnim = CABasicAnimation(keyPath: "position")
      positionAnim.fromValue = NSValue(point: NSPoint(x: startPosition.x, y: startPosition.y))
      positionAnim.toValue = NSValue(point: NSPoint(x: endPosition.x, y: endPosition.y))
      positionAnim.duration = 0.22
      positionAnim.timingFunction = CAMediaTimingFunction(name: .easeOut)

      let opacityAnim = CABasicAnimation(keyPath: "opacity")
      opacityAnim.fromValue = 0
      opacityAnim.toValue = 1
      opacityAnim.duration = 0.22
      opacityAnim.timingFunction = CAMediaTimingFunction(name: .easeOut)

      layer.add(positionAnim, forKey: "positionIn")
      layer.add(opacityAnim, forKey: "opacityIn")
    }

    logger.info("👁️ 已显示主面板")
  }

  mutating func hide(animated: Bool = false) {
    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法隐藏")
      return
    }

    if animated,
      let container = contentContainer,
      let content = container.subviews.first
    {
      container.layoutSubtreeIfNeeded()
      content.wantsLayer = true
      guard let layer = content.layer else {
        window.orderOut(nil)
        logger.info("🙈 已隐藏主面板")
        return
      }

      let bounds = container.bounds
      let origin = CGPoint(x: bounds.minX, y: bounds.minY)
      let endPosition: CGPoint = {
        switch panelDockEdge {
        case .left: return CGPoint(x: origin.x - bounds.width, y: origin.y)
        case .right: return CGPoint(x: origin.x + bounds.width, y: origin.y)
        case .top: return CGPoint(x: origin.x, y: origin.y + bounds.height)
        case .bottom: return CGPoint(x: origin.x, y: origin.y - bounds.height)
        }
      }()

      let currentPosition = layer.presentation()?.position ?? layer.position

      layer.position = endPosition
      layer.opacity = 0

      let positionAnim = CABasicAnimation(keyPath: "position")
      positionAnim.fromValue = NSValue(point: NSPoint(x: currentPosition.x, y: currentPosition.y))
      positionAnim.toValue = NSValue(point: NSPoint(x: endPosition.x, y: endPosition.y))
      positionAnim.duration = 0.2
      positionAnim.timingFunction = CAMediaTimingFunction(name: .easeIn)

      let opacityAnim = CABasicAnimation(keyPath: "opacity")
      opacityAnim.fromValue = 1
      opacityAnim.toValue = 0
      opacityAnim.duration = 0.2
      opacityAnim.timingFunction = CAMediaTimingFunction(name: .easeIn)

      // 使用 CAAnimationDelegate 避免捕获 self
      class HideCompletionProxy: NSObject, CAAnimationDelegate {
        weak var window: NSWindow?
        let logger: Logger
        init(window: NSWindow?, logger: Logger) {
          self.window = window
          self.logger = logger
        }
        func animationDidStop(_: CAAnimation, finished _: Bool) {
          window?.orderOut(nil)
          logger.info("🙈 已隐藏主面板")
        }
      }

      let group = CAAnimationGroup()
      group.animations = [positionAnim, opacityAnim]
      group.duration = 0.2
      group.timingFunction = CAMediaTimingFunction(name: .easeIn)
      let proxy = HideCompletionProxy(window: window, logger: logger)
      group.delegate = proxy
      // 将代理附着到图层，确保生命周期覆盖动画
      layer.setValue(proxy, forKey: "hideProxy")
      layer.add(group, forKey: "hideGroup")
    } else {
      window.orderOut(nil)
      logger.info("🙈 已隐藏主面板")
    }
  }

  mutating func toggle(animated: Bool = false) {
    if window?.isVisible == true {
      hide(animated: animated)
    } else {
      show(animated: animated)
    }
  }
}
