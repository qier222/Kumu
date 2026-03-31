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
        title: String(localized: "menu.previous_space", defaultValue: "Previous Space"),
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
        title: String(localized: "menu.next_space", defaultValue: "Next Space"),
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
