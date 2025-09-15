import AppKit
import Defaults
import Logging
import SwiftData
import SwiftUI

final class MenuBarService {
  private let logger = Logger(label: "com.getclipo.service.menu-bar")
  @Environment(\.openWindow) private var openWindow

  private var statusItem: NSStatusItem?
  private var resumeTimer: Timer?
  private var defaultsObserver: Task<Void, Never>?

  deinit {
    if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
    }
    resumeTimer?.invalidate()

    defaultsObserver?.cancel()
    defaultsObserver = nil
  }

  func setup() {
    setupDefaultsObserver()
  }

  func install() {
    let enabled = Defaults[.showInMenuBar]
    guard enabled else {
      return
    }

    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    self.statusItem = item

    if let button = item.button {
      if let img = NSImage(systemSymbolName: "list.clipboard", accessibilityDescription: "Clipo") {
        img.isTemplate = true
        button.image = img
      } else {
        button.title = "Clipo"
      }
      button.target = self
      button.action = #selector(statusItemClicked(_:))
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
      button.toolTip = "Clipo"
    }

    logger.info("📌 菜单栏图标已安装")
  }

  func uninstall() {
    if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
    }
    logger.info("📌 菜单栏图标已卸载")
  }

  private func setupDefaultsObserver() {
    defaultsObserver = Task {
      for await value in Defaults.updates(.showInMenuBar) {
        DispatchQueue.main.async {
          if value {
            self.install()
          } else {
            self.uninstall()
          }
        }
      }
    }
  }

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

  private func showMainWindow() {
    logger.info("🪟 点击菜单栏图标，显示主面板")
    if !Services.shared.mainWindowManager.isMainWindowVisible {
      Services.shared.mainWindowManager.show()
    }
  }

  private func showMenu() {
    guard let item = statusItem, let button = item.button else { return }
    logger.info("📜 右键打开菜单")

    let menu = buildMenu()
    // 临时设置 menu 实现原地弹出，再置空以恢复左键行为
    item.menu = menu
    button.performClick(nil)
    item.menu = nil
  }

  private func buildMenu() -> NSMenu {
    let menu = NSMenu()

    // 设置
    menu.addItem(
      makeItem(title: String(localized: "general.preferences"), action: #selector(openPreferences)))

    // 暂停监控剪贴板（子菜单）
    // let pauseRoot = NSMenuItem(title: String(localized: "menu_bar.pause_monitoring"), action: nil, keyEquivalent: "")
    // pauseRoot.submenu = buildPauseSubmenu()
    // menu.addItem(pauseRoot)

    // 分隔符
    menu.addItem(.separator())

    // 访问官网
    menu.addItem(
      makeItem(title: String(localized: "general.visit_website"), action: #selector(openWebsite)))

    // 反馈问题
    menu.addItem(
      makeItem(title: String(localized: "general.send_feedback"), action: #selector(openFeedback)))

    // 关于
    menu.addItem(
      makeItem(
        title: String(format: String(localized: "general.about_app"), "Clipo"),
        action: #selector(showAbout)))

    // 分隔符
    menu.addItem(.separator())

    // 退出
    menu.addItem(
      makeItem(
        title: String(format: String(localized: "menu.quit_app"), "Clipo"),
        action: #selector(quitApp)))

    return menu
  }

  private func buildPauseSubmenu() -> NSMenu {
    let submenu = NSMenu()

    submenu.addItem(
      makeItem(
        title: String(localized: "menu_bar.pause_indefinitely"),
        action: #selector(pauseIndefinitely)))
    submenu.addItem(
      makeItem(title: String(localized: "menu_bar.pause_15_minutes"), action: #selector(pause15m)))
    submenu.addItem(
      makeItem(title: String(localized: "menu_bar.pause_30_minutes"), action: #selector(pause30m)))
    submenu.addItem(
      makeItem(title: String(localized: "menu_bar.pause_1_hour"), action: #selector(pause1h)))
    submenu.addItem(
      makeItem(title: String(localized: "menu_bar.pause_3_hours"), action: #selector(pause3h)))
    submenu.addItem(
      makeItem(title: String(localized: "menu_bar.pause_8_hours"), action: #selector(pause8h)))

    return submenu
  }

  private func makeItem(title: String, action: Selector?) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
    item.target = self
    return item
  }

  // MARK: - Menu item handlers

  @objc private func openPreferences() {
    logger.info("⚙️ 打开偏好设置")
    let isPreferencesWindowOpen = NSApp.windows.contains {
      $0.identifier?.rawValue == "preferences"
    }
    if !isPreferencesWindowOpen {
      openWindow(id: "preferences")
    } else {
      NSApp.windows.first(where: { $0.identifier?.rawValue == "preferences" })?
        .makeKeyAndOrderFront(nil)
    }
  }

  @objc private func showAbout() {
    logger.info("ℹ️ 打开关于窗口")
    NSApp.activate(ignoringOtherApps: true)
    NSApp.orderFrontStandardAboutPanel(nil)
  }

  @objc private func openFeedback() {
    logger.info("✉️ 打开反馈页面")
    if let url = URL(string: "mailto:support@getclipo.com") {
      NSWorkspace.shared.open(url)
    }
  }

  @objc private func openWebsite() {
    logger.info("🌐 打开官网")
    if let url = URL(string: "https://getclipo.com") {
      NSWorkspace.shared.open(url)
    }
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
