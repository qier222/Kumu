import AppKit
import KeyboardShortcuts
import Logging

struct MainWindowShortcutSet {
  let nextSpace: KeyboardShortcuts.Shortcut?
  let previousSpace: KeyboardShortcuts.Shortcut?

  @MainActor
  static var current: Self {
    Self(
      nextSpace: KeyboardShortcuts.Shortcut(name: .selectNextSpace),
      previousSpace: KeyboardShortcuts.Shortcut(name: .selectPreviousSpace)
    )
  }
}

enum MainWindowShortcutCommand: Equatable {
  case nextSpace
  case previousSpace

  static func matching(event: NSEvent, shortcuts: MainWindowShortcutSet) -> Self? {
    guard event.type == .keyDown,
      let eventShortcut = KeyboardShortcuts.Shortcut(event: event)
    else {
      return nil
    }

    if eventShortcut == shortcuts.nextSpace {
      return .nextSpace
    }

    if eventShortcut == shortcuts.previousSpace {
      return .previousSpace
    }

    return nil
  }
}

extension MainWindowManager {
  @MainActor
  func installOrUpdateMainMenu() {
    let mainMenu = NSApp.mainMenu ?? NSMenu()

    // 应用菜单（第一个菜单）
    let appMenuItem: NSMenuItem
    let appMenu: NSMenu
    if let first = mainMenu.items.first, let submenu = first.submenu {
      appMenuItem = first
      appMenu = submenu
    } else {
      appMenuItem = NSMenuItem()
      mainMenu.addItem(appMenuItem)
      appMenu = NSMenu(title: Constants.appName)
      appMenuItem.submenu = appMenu
    }

    // 新增 隐藏的菜单
    let hiddenMenuTitle = "HiddenMenu"
    let hiddenMenuItem: NSMenuItem
    if let existing = mainMenu.items.first(where: { $0.submenu?.title == hiddenMenuTitle }) {
      hiddenMenuItem = existing
    } else {
      hiddenMenuItem = NSMenuItem(title: hiddenMenuTitle, action: nil, keyEquivalent: "")
      mainMenu.addItem(hiddenMenuItem)
    }

    let hiddenMenu = hiddenMenuItem.submenu ?? NSMenu(title: hiddenMenuTitle)
    hiddenMenuItem.submenu = hiddenMenu
    // 隐藏整个菜单，但仍允许快捷键触发
    hiddenMenuItem.isHidden = true

    // 上一个空间
    let prevSpace =
      hiddenMenu.items.first(where: { $0.action == #selector(selectPreviousSpaceFromMenu) })
      ?? NSMenuItem(
        title: L10n.shared["menu.previous_space"],
        action: #selector(selectPreviousSpaceFromMenu),
        keyEquivalent: ""
      )
    prevSpace.target = self
    prevSpace.setShortcut(for: .selectPreviousSpace)
    prevSpace.allowsKeyEquivalentWhenHidden = true
    if !hiddenMenu.items.contains(prevSpace) { hiddenMenu.addItem(prevSpace) }

    // 下一个空间
    let nextSpace =
      hiddenMenu.items.first(where: { $0.action == #selector(selectNextSpaceFromMenu) })
      ?? NSMenuItem(
        title: L10n.shared["menu.next_space"],
        action: #selector(selectNextSpaceFromMenu),
        keyEquivalent: ""
      )
    nextSpace.target = self
    nextSpace.setShortcut(for: .selectNextSpace)
    nextSpace.allowsKeyEquivalentWhenHidden = true
    if !hiddenMenu.items.contains(nextSpace) { hiddenMenu.addItem(nextSpace) }

    // 安装主菜单
    if NSApp.mainMenu == nil { NSApp.mainMenu = mainMenu }
    logger.info("📋 MainWindow shortcuts installed/updated")
  }

  @MainActor
  func installMainWindowShortcutMonitor() {
    guard mainWindowShortcutMonitor == nil else { return }

    mainWindowShortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) {
      [weak self] event in
      guard let self, self.isMainWindowVisible else {
        return event
      }

      let command = MainActor.assumeIsolated {
        MainWindowShortcutCommand.matching(event: event, shortcuts: .current)
      }

      guard let command else {
        return event
      }

      self.performSpaceShortcut(command, source: "local key monitor")
      return nil
    }

    logger.info("⌨️ MainWindow local shortcut monitor installed")
  }

  @objc private func selectNextSpaceFromMenu() {
    performSpaceShortcut(.nextSpace, source: "main menu")
  }

  @objc private func selectPreviousSpaceFromMenu() {
    performSpaceShortcut(.previousSpace, source: "main menu")
  }

  private func performSpaceShortcut(_ command: MainWindowShortcutCommand, source: String) {
    guard isMainWindowVisible else {
      logger.info("🔴 MainWindow is not visible, skip trigger \(command)")
      return
    }

    switch command {
    case .nextSpace:
      let msg = Notifications.SelectNextSpace()
      NotificationCenter.default.post(msg, subject: nil)
      logger.info("➡️ Trigger next space from \(source)")
    case .previousSpace:
      let msg = Notifications.SelectPreviousSpace()
      NotificationCenter.default.post(msg, subject: nil)
      logger.info("⬅️ Trigger previous space from \(source)")
    }
  }

}
