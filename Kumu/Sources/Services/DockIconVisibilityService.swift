import AppKit
import Logging

final class DockIconVisibilityService {
  private let logger = Logger(label: Constants.loggerLabel("service.dock-icon"))
  private var observers: [NSObjectProtocol] = []
  private var refreshTask: Task<Void, Never>?
  private var isStarted = false

  deinit {
    stop()
  }

  func start() {
    guard !isStarted else { return }

    isStarted = true
    installWindowObservers()
    refreshSoon()
    logger.info("🧭 Dock 图标可见性监听已启动")
  }

  func stop() {
    guard isStarted else { return }

    refreshTask?.cancel()
    refreshTask = nil
    observers.forEach(NotificationCenter.default.removeObserver)
    observers.removeAll()
    isStarted = false
    logger.info("🧹 Dock 图标可见性监听已停止")
  }

  func refreshSoon() {
    refreshTask?.cancel()
    refreshTask = Task { @MainActor [weak self] in
      await Task.yield()
      self?.refresh()
    }
  }

  private func installWindowObservers() {
    let names: [Notification.Name] = [
      NSWindow.didBecomeKeyNotification,
      NSWindow.didBecomeMainNotification,
      NSWindow.didResignKeyNotification,
      NSWindow.didResignMainNotification,
      NSWindow.didMiniaturizeNotification,
      NSWindow.didDeminiaturizeNotification,
      NSWindow.willCloseNotification,
    ]

    observers = names.map { name in
      NotificationCenter.default.addObserver(
        forName: name,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.refreshSoon()
      }
    }
  }

  @MainActor
  private func refresh() {
    let shouldShowDockIcon = hasOpenNonFloatingWindow()
    let targetPolicy: NSApplication.ActivationPolicy = shouldShowDockIcon ? .regular : .accessory

    guard NSApp.activationPolicy() != targetPolicy else {
      return
    }

    if NSApp.setActivationPolicy(targetPolicy) {
      logger.info("🧭 Dock 图标已\(shouldShowDockIcon ? "显示" : "隐藏")")
    } else {
      logger.warning("⚠️ Dock 图标状态切换失败")
    }
  }

  @MainActor
  private func hasOpenNonFloatingWindow() -> Bool {
    NSApp.windows.contains { window in
      shouldCountAsOpenNonFloatingWindow(window)
    }
  }

  @MainActor
  private func shouldCountAsOpenNonFloatingWindow(_ window: NSWindow) -> Bool {
    guard window.isVisible || window.isMiniaturized else {
      return false
    }

    if let panel = window as? NSPanel, panel.isFloatingPanel {
      return false
    }

    if window === Services.shared.mainWindowManager.window {
      return false
    }

    let className = String(describing: type(of: window))
    let ignoredClassNameFragments = ["StatusBar", "Menu", "Popover"]
    if ignoredClassNameFragments.contains(where: { className.contains($0) }) {
      return false
    }

    return true
  }
}
