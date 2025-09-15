import AppKit
import Logging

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
      appMenu = NSMenu(title: "Clipo")
      appMenuItem.submenu = appMenu
    }

    // 新增 隐藏的菜单（包含 上一个/下一个 空间）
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
    let prevItem =
      hiddenMenu.items.first(where: { $0.action == #selector(selectPreviousSpaceFromMenu) })
      ?? NSMenuItem(
        title: String(localized: "menu.previous_space", defaultValue: "Previous Space"),
        action: #selector(selectPreviousSpaceFromMenu),
        keyEquivalent: ""
      )
    prevItem.target = self
    prevItem.setShortcut(for: .selectPreviousSpace)
    prevItem.allowsKeyEquivalentWhenHidden = true
    if !hiddenMenu.items.contains(prevItem) { hiddenMenu.addItem(prevItem) }

    // 下一个空间
    let nextItem =
      hiddenMenu.items.first(where: { $0.action == #selector(selectNextSpaceFromMenu) })
      ?? NSMenuItem(
        title: String(localized: "menu.next_space", defaultValue: "Next Space"),
        action: #selector(selectNextSpaceFromMenu),
        keyEquivalent: ""
      )
    nextItem.target = self
    nextItem.setShortcut(for: .selectNextSpace)
    nextItem.allowsKeyEquivalentWhenHidden = true
    if !hiddenMenu.items.contains(nextItem) { hiddenMenu.addItem(nextItem) }

    // 安装主菜单
    if NSApp.mainMenu == nil { NSApp.mainMenu = mainMenu }
    logger.info("📋 MainWindow shortcuts installed/updated")
  }

  @objc private func selectNextSpaceFromMenu() {
    let isMainWindowVisible = Services.shared.mainWindowManager.isMainWindowVisible
    guard isMainWindowVisible else {
      logger.info("🔴 MainWindow is not visible, skip trigger next space")
      return
    }
    let msg = Notifications.SelectNextSpace()
    NotificationCenter.default.post(msg, subject: nil)
    logger.info("➡️ Trigger next space from main window shortcuts")
  }

  @objc private func selectPreviousSpaceFromMenu() {
    let isMainWindowVisible = Services.shared.mainWindowManager.isMainWindowVisible
    guard isMainWindowVisible else {
      logger.info("🔴 MainWindow is not visible, skip trigger previous space")
      return
    }
    let msg = Notifications.SelectPreviousSpace()
    NotificationCenter.default.post(msg, subject: nil)
    logger.info("⬅️ Trigger previous space from main window shortcuts")
  }
}
