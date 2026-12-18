import AppKit
import Defaults
import KeyboardShortcuts
import Logging
import SwiftUI

final class MenuBarService: NSObject {
  private let logger = Logger(label: Constants.loggerLabel("service.menu-bar"))
  @Environment(\.openWindow) private var openWindow

  private enum AssetNames {
    static let menuBarIcon = NSImage.Name("MenuBarIcon")
  }

  private enum LaunchPopoverLayout {
    static let screenHorizontalPadding: CGFloat = 8
    static let topOffset: CGFloat = 6
    static let retryInterval: TimeInterval = 0.15
    static let retryCount = 12
    static let autoDismissInterval: TimeInterval = 10
    static let invalidAnchorThreshold: CGFloat = 40
  }

  private var statusItem: NSStatusItem?
  private var startupPopoverWindow: NSPanel?
  private var launchPopoverCloseTimer: Timer?
  private var launchPopoverRetryTimer: Timer?
  private var resumeTimer: Timer?
  private var defaultsObserver: Task<Void, Never>?
  private var hasShownLaunchPopover = false

  deinit {
    startupPopoverWindow?.close()
    launchPopoverCloseTimer?.invalidate()
    launchPopoverRetryTimer?.invalidate()
    if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
    }
    resumeTimer?.invalidate()

    defaultsObserver?.cancel()
    defaultsObserver = nil
  }

  func setup() {
    setupDefaultsObserver()
    setMenuBarVisibility(Defaults[.showInMenuBar])
  }

  func install() {
    guard statusItem == nil else {
      return
    }

    let enabled = Defaults[.showInMenuBar]
    guard enabled else {
      return
    }

    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    self.statusItem = item

    if let button = item.button {
      if let image = makeMenuBarImage() {
        button.image = image
      } else {
        button.title = Constants.appName
      }
      button.target = self
      button.action = #selector(statusItemClicked(_:))
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
      button.toolTip = Constants.appName
    }

    logger.info("📌 菜单栏图标已安装")
    scheduleLaunchPopoverIfNeeded()
  }

  private func makeMenuBarImage() -> NSImage? {
    if let assetImage = NSImage(named: AssetNames.menuBarIcon)?.copy() as? NSImage {
      assetImage.isTemplate = true
      assetImage.accessibilityDescription = Constants.appName
      return assetImage
    }

    if let symbolImage = NSImage(
      systemSymbolName: "list.clipboard", accessibilityDescription: Constants.appName)
    {
      symbolImage.isTemplate = true
      return symbolImage
    }

    return nil
  }

  func uninstall() {
    startupPopoverWindow?.close()
    startupPopoverWindow = nil
    launchPopoverCloseTimer?.invalidate()
    launchPopoverCloseTimer = nil
    launchPopoverRetryTimer?.invalidate()
    launchPopoverRetryTimer = nil
    if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
    }
    logger.info("📌 菜单栏图标已卸载")
  }

  private func setupDefaultsObserver() {
    defaultsObserver?.cancel()
    defaultsObserver = Task { [weak self] in
      for await value in Defaults.updates(.showInMenuBar) {
        guard let self else { return }
        self.setMenuBarVisibility(value)
      }
    }
  }

  private func setMenuBarVisibility(_ enabled: Bool) {
    if Thread.isMainThread {
      applyMenuBarVisibility(enabled)
    } else {
      performSelector(
        onMainThread: #selector(applyMenuBarVisibilityFromSelector(_:)),
        with: NSNumber(value: enabled), waitUntilDone: false)
    }
  }

  @objc private func applyMenuBarVisibilityFromSelector(_ value: NSNumber) {
    applyMenuBarVisibility(value.boolValue)
  }

  private func applyMenuBarVisibility(_ enabled: Bool) {
    if enabled {
      install()
    } else {
      uninstall()
    }
  }

  @MainActor
  @objc private func statusItemClicked(_: Any?) {
    guard let event = NSApp.currentEvent else {
      showMainWindow()
      return
    }

    let isRightClick =
      event.type == .rightMouseUp
      || (event.type == .leftMouseUp && event.modifierFlags.contains(.control))

    if isRightClick {
      showMenu()
    } else {
      showMainWindow()
    }
  }

  private func scheduleLaunchPopoverIfNeeded() {
    guard !hasShownLaunchPopover else { return }

    showLaunchPopoverWhenReady(retryCount: LaunchPopoverLayout.retryCount)
  }

  private func showLaunchPopoverWhenReady(retryCount: Int) {
    guard !hasShownLaunchPopover else { return }
    guard let button = statusItem?.button else {
      logger.warning("⚠️ 启动提示未显示，statusItem.button 不存在")
      return
    }

    guard let buttonWindow = button.window else {
      guard retryCount > 0 else {
        logger.warning("⚠️ 启动提示未显示，菜单栏按钮窗口尚未就绪")
        return
      }

      scheduleLaunchPopoverRetry(retryCount: retryCount)
      return
    }

    let popoverSize = LaunchPopoverView.preferredSize
    let screenVisibleFrame =
      buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
    guard let anchorMidX = resolveAnchorMidX(
      accessibilityFrame: button.accessibilityFrame(),
      buttonWindowFrame: buttonWindow.frame,
      buttonRectInWindow: button.convert(button.bounds, to: nil),
      buttonWindow: buttonWindow,
      screenVisibleFrame: screenVisibleFrame
    ) else {
      guard retryCount > 0 else {
        logger.warning("⚠️ 启动提示未显示，菜单栏图标位置仍未就绪")
        return
      }

      scheduleLaunchPopoverRetry(retryCount: retryCount)
      return
    }
    let preferredX = anchorMidX - (popoverSize.width / 2)
    let minX = screenVisibleFrame.minX + LaunchPopoverLayout.screenHorizontalPadding
    let maxX =
      screenVisibleFrame.maxX - popoverSize.width - LaunchPopoverLayout.screenHorizontalPadding
    let clampedX = min(max(preferredX, minX), maxX)
    let origin = NSPoint(
      x: clampedX,
      y: screenVisibleFrame.maxY - popoverSize.height - LaunchPopoverLayout.topOffset
    )
    let panel = makeLaunchPopoverPanel(origin: origin, size: popoverSize)

    startupPopoverWindow?.close()
    startupPopoverWindow = panel
    panel.orderFrontRegardless()
    hasShownLaunchPopover = true
    logger.info("💬 已展示应用启动提示")

    launchPopoverCloseTimer?.invalidate()
    launchPopoverCloseTimer = Timer.scheduledTimer(
      withTimeInterval: LaunchPopoverLayout.autoDismissInterval, repeats: false
    ) {
      [weak self] _ in
      self?.dismissLaunchPopover(reason: "启动提示计时结束")
    }
  }

  private func dismissLaunchPopover(reason: String) {
    logger.info("🫥 \(reason)，准备关闭启动提示")
    launchPopoverCloseTimer?.invalidate()
    launchPopoverCloseTimer = nil
    launchPopoverRetryTimer?.invalidate()
    launchPopoverRetryTimer = nil
    startupPopoverWindow?.close()
    startupPopoverWindow = nil
  }

  private func scheduleLaunchPopoverRetry(retryCount: Int) {
    launchPopoverRetryTimer?.invalidate()
    launchPopoverRetryTimer = Timer.scheduledTimer(
      withTimeInterval: LaunchPopoverLayout.retryInterval,
      repeats: false
    ) { [weak self] _ in
      self?.launchPopoverRetryTimer = nil
      self?.showLaunchPopoverWhenReady(retryCount: retryCount - 1)
    }
  }

  private func makeLaunchPopoverPanel(origin: NSPoint, size: NSSize) -> NSPanel {
    let panel = NSPanel(
      contentRect: NSRect(origin: origin, size: size),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    panel.isFloatingPanel = true
    panel.level = .statusBar
    panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    panel.ignoresMouseEvents = false

    let hostingView = NSHostingView(
      rootView: LaunchPopoverView { [weak self] in
        self?.dismissLaunchPopover(reason: "用户点击提示")
      })
    hostingView.frame = NSRect(origin: .zero, size: size)
    hostingView.autoresizingMask = [.width, .height]
    panel.contentView = hostingView

    return panel
  }

  private func resolveAnchorMidX(
    accessibilityFrame: NSRect,
    buttonWindowFrame: NSRect,
    buttonRectInWindow: NSRect,
    buttonWindow: NSWindow,
    screenVisibleFrame: NSRect
  ) -> CGFloat? {
    let convertedFrame = buttonWindow.convertToScreen(buttonRectInWindow)
    let candidates = [
      accessibilityFrame.midX,
      buttonWindowFrame.midX,
      buttonWindowFrame.minX + buttonRectInWindow.midX,
      convertedFrame.midX,
    ]
    let validCandidates = candidates.filter { candidate in
      candidate >= screenVisibleFrame.minX + LaunchPopoverLayout.invalidAnchorThreshold
        && candidate <= screenVisibleFrame.maxX
    }

    if let resolved = validCandidates.max() {
      return resolved
    }

    return nil
  }

  private func showMainWindow() {
    logger.info("🪟 点击菜单栏图标，显示主面板")
    if !Services.shared.mainWindowManager.isMainWindowVisible {
      Services.shared.mainWindowManager.show()
    }
  }

  @MainActor
  private func showMenu() {
    guard let item = statusItem, let button = item.button else { return }
    logger.info("📜 右键打开菜单")

    let menu = buildMenu()
    // 临时设置 menu 实现原地弹出，再置空以恢复左键行为
    item.menu = menu
    button.performClick(nil)
    item.menu = nil
  }

  @MainActor
  private func buildMenu() -> NSMenu {
    let menu = NSMenu()

    menu.addItem(
      makeItem(
        title: String(format: L10n.shared["menu.open_app"], Constants.appName),
        action: #selector(openMainWindowFromMenu),
        shortcut: .activateApp
      ))
    menu.addItem(
      makeItem(
        title: L10n.shared["menu.pick_color"],
        action: #selector(pickColorFromScreen),
        shortcut: .pickColorFromScreen
      ))
    menu.addItem(.separator())

    // 设置
    menu.addItem(
      makeItem(title: L10n.shared["general.preferences"], action: #selector(openPreferences)))
    menu.addItem(
      makeItem(title: L10n.shared["usage_stats.title"], action: #selector(openStatistics)))

    // 暂停监控剪贴板（子菜单）
    // let pauseRoot = NSMenuItem(title: L10n.shared["menu_bar.pause_monitoring"], action: nil, keyEquivalent: "")
    // pauseRoot.submenu = buildPauseSubmenu()
    // menu.addItem(pauseRoot)

    // 分隔符
    menu.addItem(.separator())

    // 访问 GitHub 仓库
    menu.addItem(
      makeItem(
        title: L10n.shared["general.visit_website"],
        action: #selector(openGitHubRepository)))

    // 反馈问题
    menu.addItem(
      makeItem(title: L10n.shared["general.send_feedback"], action: #selector(openFeedback)))

    // 检查更新
    menu.addItem(
      makeItem(
        title: L10n.shared["general.check_for_updates"],
        action: #selector(checkForUpdates)))

    // 关于
    menu.addItem(
      makeItem(
        title: String(format: L10n.shared["general.about_app"], Constants.appName),
        action: #selector(showAbout)))

    // 分隔符
    menu.addItem(.separator())

    // 退出
    menu.addItem(
      makeItem(
        title: String(format: L10n.shared["menu.quit_app"], Constants.appName),
        action: #selector(quitApp)))

    return menu
  }

  private func buildPauseSubmenu() -> NSMenu {
    let submenu = NSMenu()

    submenu.addItem(
      makeItem(
        title: L10n.shared["menu_bar.pause_indefinitely"],
        action: #selector(pauseIndefinitely)))
    submenu.addItem(
      makeItem(title: L10n.shared["menu_bar.pause_15_minutes"], action: #selector(pause15m)))
    submenu.addItem(
      makeItem(title: L10n.shared["menu_bar.pause_30_minutes"], action: #selector(pause30m)))
    submenu.addItem(
      makeItem(title: L10n.shared["menu_bar.pause_1_hour"], action: #selector(pause1h)))
    submenu.addItem(
      makeItem(title: L10n.shared["menu_bar.pause_3_hours"], action: #selector(pause3h)))
    submenu.addItem(
      makeItem(title: L10n.shared["menu_bar.pause_8_hours"], action: #selector(pause8h)))

    return submenu
  }

  private func makeItem(title: String, action: Selector?) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
    item.target = self
    return item
  }

  @MainActor
  private func makeItem(
    title: String,
    action: Selector?,
    shortcut: KeyboardShortcuts.Name
  ) -> NSMenuItem {
    let item = makeItem(title: title, action: action)
    item.setShortcut(for: shortcut)
    return item
  }

  // MARK: - Menu item handlers

  @objc private func openMainWindowFromMenu() {
    logger.info("🪟 从菜单栏菜单打开主面板")
    showMainWindow()
  }

  @objc private func openPreferences() {
    logger.info("⚙️ 打开偏好设置")
    WindowPresenter.showWindow(id: "preferences") {
      openWindow(id: "preferences")
    }
  }

  @objc private func showAbout() {
    logger.info("ℹ️ 打开偏好设置关于页")
    Services.shared.appState.selectPreferenceTab(.about)
    WindowPresenter.showWindow(id: "preferences") {
      openWindow(id: "preferences")
    }
  }

  @objc private func openStatistics() {
    logger.info("📊 打开使用统计窗口")
    WindowPresenter.showWindow(id: "statistics") {
      openWindow(id: "statistics")
    }
  }

  @objc private func checkForUpdates() {
    logger.info("⬆️ 从菜单栏菜单检查更新")
    Services.shared.softwareUpdateService.checkForUpdates()
  }

  @objc private func pickColorFromScreen() {
    logger.info("🎨 从菜单栏菜单打开屏幕取色")
    // 让菜单先完成关闭，再拉起系统取色器，避免与 NSMenu 的事件跟踪冲突。
    Task { @MainActor in
      Services.shared.colorSamplerService.pickColorFromScreen()
    }
  }

  @objc private func openFeedback() {
    logger.info("✉️ 打开反馈页面")
    NSWorkspace.shared.open(Constants.feedbackURL)
  }

  @objc private func openGitHubRepository() {
    logger.info("🌐 打开 GitHub 仓库")
    NSWorkspace.shared.open(Constants.githubRepositoryURL)
  }

  @objc private func quitApp() {
    logger.info("👋 退出应用")
    NSApp.terminate(nil)
  }

  private func pause(for interval: TimeInterval?) {
    resumeTimer?.invalidate()
    Services.shared.pasteboardMonitor.stopMonitoring()
    if let interval: TimeInterval {
      logger.info("⏸️ 暂停监控，持续 \(interval) 秒")
      resumeTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) {
        [weak self] _ in
        self?.resumeMonitoring()
      }
    } else {
      logger.info("⏸️ 已无限期暂停监控")
    }
  }

  private func resumeMonitoring() {
    logger.info("▶️ 恢复剪贴板监控")
    Services.shared.pasteboardMonitor.startMonitoring()
    resumeTimer?.invalidate()
    resumeTimer = nil
  }

  @objc private func pauseIndefinitely() { pause(for: nil) }
  @objc private func pause15m() { pause(for: 15 * 60) }
  @objc private func pause30m() { pause(for: 30 * 60) }
  @objc private func pause1h() { pause(for: 60 * 60) }
  @objc private func pause3h() { pause(for: 3 * 60 * 60) }
  @objc private func pause8h() { pause(for: 8 * 60 * 60) }
}

private struct LaunchPopoverView: View {
  static let message = L10n.shared["menu_bar.launch_ready"]
  static let fontSize: CGFloat = 13
  static let appKitFontWeight: NSFont.Weight = .medium
  static let swiftUIFontWeight: Font.Weight = .medium
  static let horizontalPadding: CGFloat = 12
  static let verticalPadding: CGFloat = 10
  static let outerPadding: CGFloat = 4
  static let pointerHeight: CGFloat = 5
  static let pointerWidth: CGFloat = 15
  static let fillColor = Color.black.opacity(0.96)
  static let preferredSize: NSSize = {
    let font = NSFont.systemFont(ofSize: fontSize, weight: appKitFontWeight)
    let textWidth = ceil((message as NSString).size(withAttributes: [.font: font]).width)
    let width = textWidth + horizontalPadding * 2 + outerPadding * 2
    let height =
      ceil(font.ascender - font.descender) + verticalPadding * 2 + outerPadding * 2 + pointerHeight
    return NSSize(width: width, height: height)
  }()

  let onTap: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      TrianglePointer()
        .fill(Self.fillColor)
        .frame(width: Self.pointerWidth, height: Self.pointerHeight)

      Text(Self.message)
        .font(.system(size: Self.fontSize, weight: Self.swiftUIFontWeight))
        .foregroundStyle(.white)
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.vertical, Self.verticalPadding)
        .background(
          Capsule(style: .continuous)
            .fill(Self.fillColor)
        )
        .offset(y: -1)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .padding(Self.outerPadding)
    .contentShape(Rectangle())
    .onTapGesture {
      onTap()
    }
  }
}

private struct TrianglePointer: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.move(to: CGPoint(x: rect.midX, y: rect.minY))
    path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
    path.closeSubpath()
    return path
  }
}
