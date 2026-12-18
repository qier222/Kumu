import AppKit
import Defaults
import KeyboardShortcuts
import Logging
import QuartzCore
import SwiftData
import SwiftUI

final class MainWindowManager {
  let logger = Logger(label: Constants.loggerLabel("main-window.manager"))
  private var panelDockEdge: PanelDockEdge = Defaults[.panelDockEdge]
  private var defaultsObserver: Task<Void, Never>?
  private var clipRecordDragMonitorTimer: Timer?
  private let clipRecordDragMonitorInterval: TimeInterval = 0.05
  private var visibilityTransitionID: UInt64 = 0

  var isMainWindowVisible: Bool = false
  var window: NonactivatingPanel?
  var mainWindowShortcutMonitor: Any?
  private var contentContainer: NSView?
  private let modelContext: ModelContext
  private let appState: AppState
  private let edgeMargin: CGFloat = 4
  weak var usageStatsStorageService: UsageStatsStorageService?
  weak var catCompanionWindowManager: CatCompanionWindowManager?

  init(modelContext: ModelContext, appState: AppState) {
    self.modelContext = modelContext
    self.appState = appState
    setupDefaultsObserver()
  }

  private func getWindowRect(on screen: NSScreen) -> NSRect {
    let visible = screen.visibleFrame
    let menuBarHeight: CGFloat = 30  // NSStatusBar.system.thickness is broken
    let full = screen.frame
    let verticalPanelHeight = full.height - menuBarHeight - edgeMargin
    let horizontalCardCountPerRow = CGFloat(MainWindowManager.getHorizontalCardCount())
    let horizontalPanelWidth =
      horizontalCardCountPerRow * UISizes.CardSize.width + UISizes.CardMargin
      * (horizontalCardCountPerRow) + UISizes.MainWindowMargin * 2

    if panelDockEdge == .left {
      return NSRect(
        x: visible.minX + edgeMargin,
        y: full.minY + edgeMargin,
        width: UISizes.VerticalMainWindowWidth,
        height: verticalPanelHeight)
    } else if panelDockEdge == .right {
      return NSRect(
        x: full.maxX - UISizes.VerticalMainWindowWidth - edgeMargin,
        y: visible.minY + edgeMargin,
        width: UISizes.VerticalMainWindowWidth,
        height: verticalPanelHeight)
    } else if panelDockEdge == .top {
      return NSRect(
        x: full.minX + (full.width - horizontalPanelWidth) / 2,
        y: visible.maxY - UISizes.HorizontalMainWindowHeight - edgeMargin,
        width: horizontalPanelWidth,
        height: UISizes.HorizontalMainWindowHeight
      )
    } else {
      return NSRect(
        x: full.minX + (full.width - horizontalPanelWidth) / 2,
        y: full.minY + edgeMargin,
        width: horizontalPanelWidth,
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

  func createIfNeeded() {
    guard let screen = NSScreen.main else {
      logger.error("❌ 无法找到主屏幕")
      return
    }

    let windowRect = getWindowRect(on: screen)

    if window == nil {
      let panel = NonactivatingPanel(
        contentRect: windowRect,
        styleMask: MainWindowAppearance.panelStyleMask,
        backing: .buffered,
        defer: false
      )

      MainWindowAppearance.configure(panel)
      window = panel

      // 初次创建主窗口时安装主菜单
      Task { @MainActor [weak self] in
        self?.installOrUpdateMainMenu()
        self?.installMainWindowShortcutMonitor()
      }
    } else {
      window?.setFrame(windowRect, display: true)
    }

    let rootView = MainWindow()
      .environment(\.modelContext, modelContext)
      .environment(appState)

    if let panel = window {
      let container = NSView(frame: NSRect(origin: .zero, size: windowRect.size))
      container.wantsLayer = true
      container.layer?.backgroundColor = NSColor.clear.cgColor
      container.layer?.cornerRadius = MainWindowAppearance.cornerRadius
      container.layer?.cornerCurve = .continuous
      container.layer?.masksToBounds = true
      container.autoresizingMask = [.width, .height]

      let hosting = NSHostingView(rootView: rootView)
      hosting.frame = container.bounds
      hosting.autoresizingMask = [.width, .height]

      container.addSubview(hosting)
      panel.contentView = container
      contentContainer = container
      catCompanionWindowManager?.attach(to: panel)
    }
    logger.info("🪟 主面板已创建/更新")
  }

  func show(animated: Bool = true) {
    stopClipRecordDragMonitoring()
    Services.shared.pasteboardMonitor.bumpActivity()
    Task { @MainActor in
      MemoryCacheCoordinator.shared.notifyMainWindowShown()
    }

    let wasVisible = isMainWindowVisible
    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法显示")
      return
    }

    visibilityTransitionID &+= 1
    if let content = contentContainer?.subviews.first, let layer = content.layer {
      layer.removeAnimation(forKey: "hideGroup")
      layer.removeAnimation(forKey: "positionIn")
      layer.removeAnimation(forKey: "opacityIn")
    }

    let keyScreen = NSApplication.shared.keyWindow?.screen
    let mouseScreen: NSScreen? = NSScreen.screens.first(where: {
      NSMouseInRect(NSEvent.mouseLocation, $0.frame, false)
    })

    let targetScreen = keyScreen ?? mouseScreen ?? NSScreen.main
    let visibleRect = targetScreen.map { getWindowRect(on: $0) }

    if let visibleRect { window.setFrame(visibleRect, display: true) }

    // 记录当前活跃应用并启用窗口焦点
    window.recordActiveAppAndEnableKeyWindow()

    // 全局快捷键触发时 Kumu 仍在后台，需要跨应用置顶，同时仅让面板自身接收键盘事件。
    window.showOverActiveApplication()
    catCompanionWindowManager?.show(
      attachedTo: window,
      animated: animated,
      selectsNewAction: !wasVisible
    )

    isMainWindowVisible = true
    NotificationCenter.default.post(Notifications.MainWindowShown(), subject: nil)
    Services.shared.dockIconVisibilityService.refreshSoon()
    if !wasVisible {
      Task {
        await usageStatsStorageService?.recordWindowOpen()
      }
    }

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

    logger.debug("👁️ 已显示主面板")
  }

  func hide(animated: Bool = true, hidesActionsPopover: Bool = true) {
    stopClipRecordDragMonitoring()

    guard let window = self.window else {
      logger.warning("⚠️ 主面板未初始化，无法隐藏")
      return
    }

    visibilityTransitionID &+= 1
    let currentTransitionID = visibilityTransitionID

    catCompanionWindowManager?.hide(animated: animated)

    if hidesActionsPopover {
      Services.shared.actionsPanelManager.hide()
    }
    appState.hideDetailPopover()

    let mainWindowHiddenMessage = Notifications.MainWindowHidden()
    NotificationCenter.default.post(mainWindowHiddenMessage, subject: nil)

    if animated,
      let container = contentContainer,
      let content = container.subviews.first
    {
      container.layoutSubtreeIfNeeded()
      content.wantsLayer = true
      guard let layer = content.layer else {
        isMainWindowVisible = false
        window.orderOut(nil)
        logger.debug("🙈 已隐藏主面板")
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

      let group = CAAnimationGroup()
      group.animations = [positionAnim, opacityAnim]
      group.duration = 0.2
      group.timingFunction = CAMediaTimingFunction(name: .easeIn)

      CATransaction.begin()
      CATransaction.setCompletionBlock { [weak self] in
        guard let self = self, self.visibilityTransitionID == currentTransitionID else { return }
        self.isMainWindowVisible = false
        self.window?.orderOut(nil)
        Services.shared.dockIconVisibilityService.refreshSoon()
        self.logger.debug("🙈 已隐藏主面板")
      }
      layer.add(group, forKey: "hideGroup")
      CATransaction.commit()
    } else {
      isMainWindowVisible = false
      window.orderOut(nil)
      Services.shared.dockIconVisibilityService.refreshSoon()
      logger.debug("🙈 已隐藏主面板")
    }
  }

  /// 禁用窗口焦点用于粘贴操作
  func disableKeyWindowForPaste() {
    window?.disableKeyWindowForPaste()
    logger.info("🔒 已禁用主窗口焦点用于粘贴")
  }

  /// 聚焦到粘贴目标应用
  func focusOnPasteTargetApp() {
    window?.focusOnPasteTargetApp()
    logger.info("🎯 已聚焦到粘贴目标应用")
  }

  func getPasteTargetApp() -> NSRunningApplication? {
    window?.getPasteTargetApp()
  }

  /// 恢复窗口焦点
  func restoreKeyWindowAfterPaste() {
    window?.restoreKeyWindowAfterPaste()
    logger.info("🔑 已恢复主窗口焦点")
  }

  func beginClipRecordDragMonitoring() {
    stopClipRecordDragMonitoring()

    guard let window, window.isVisible else { return }

    let timer = Timer(
      timeInterval: clipRecordDragMonitorInterval,
      repeats: true
    ) { [weak self] _ in
      self?.handleClipRecordDragTick()
    }
    clipRecordDragMonitorTimer = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  private func setupDefaultsObserver() {
    defaultsObserver = Task { @MainActor [weak self] in
      for await value in Defaults.updates(.panelDockEdge) {
        guard let self else { return }
        panelDockEdge = value
        self.logger.info("🔁 停靠方向变化，更新窗口尺寸: \(value)")
        self.updateVisibleWindowFrame()
      }
    }
  }

  private func updateVisibleWindowFrame() {
    guard
      let window,
      window.isVisible,
      let screen = window.screen ?? NSScreen.main
    else {
      return
    }

    window.setFrame(getWindowRect(on: screen), display: true)
    catCompanionWindowManager?.attach(to: window)
  }

  static func getHorizontalCardCount() -> Int {
    let screenWidth = NSScreen.main?.frame.width ?? 0
    return horizontalCardCount(forScreenWidth: screenWidth)
  }

  static func horizontalCardCount(forScreenWidth screenWidth: CGFloat) -> Int {
    let listWidth = screenWidth - UISizes.MainWindowMargin * 2 - UISizes.CardMargin * 2
    let cardCount = Int(listWidth / UISizes.CardSize.width)
    return min(max(cardCount, 1), 5)
  }

  deinit {
    clipRecordDragMonitorTimer?.invalidate()
    defaultsObserver?.cancel()
    if let mainWindowShortcutMonitor {
      NSEvent.removeMonitor(mainWindowShortcutMonitor)
    }
  }

  private func handleClipRecordDragTick() {
    guard let window, window.isVisible else {
      stopClipRecordDragMonitoring()
      return
    }

    if NSEvent.pressedMouseButtons == 0 {
      stopClipRecordDragMonitoring()
      return
    }

    let mouseLocation = NSEvent.mouseLocation
    guard !window.frame.contains(mouseLocation) else { return }

    logger.info("🫥 ClipRecord 已拖出主面板范围，隐藏主面板")
    stopClipRecordDragMonitoring()
    hide(animated: false)
  }

  private func stopClipRecordDragMonitoring() {
    clipRecordDragMonitorTimer?.invalidate()
    clipRecordDragMonitorTimer = nil
    guard let draggingClipRecordID = appState.draggingClipRecordID else { return }
    Task { @MainActor in
      // drop 可能晚于面板隐藏到达，清理要晚于 Space 兜底窗口。
      try? await Task.sleep(for: AppState.clipRecordDragCleanupDelay)
      guard appState.draggingClipRecordID == draggingClipRecordID else { return }
      appState.clearDraggingClipRecord()
    }
  }
}
