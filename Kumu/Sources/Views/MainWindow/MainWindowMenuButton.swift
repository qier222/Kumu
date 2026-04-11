import AppKit
import Logging
import SwiftUI

public struct MainWindowMenuButton: View {

  @Environment(\.openWindow) private var openWindow

  public var body: some View {
    Button(action: showMenu) {
      Image(systemName: "ellipsis")
        .foregroundColor(.primary)
        .font(.system(size: 13, weight: .semibold))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    .buttonBorderShape(.circle)
    .buttonStyle(.glass)
    .frame(width: 36, height: 36, alignment: .center)
  }

  private func showMenu() {
    guard let window = NSApp.keyWindow, let contentView = window.contentView else { return }

    let menu = NSMenu()

    // 创建菜单项
    let menuItems: [(String, (() -> Void)?)] = [
      (String(localized: "general.preferences"), { openWindow(id: "preferences") }),
      (String(localized: "usage_stats.title"), { openUsageWindow() }),
      (String(localized: "menu.pick_color"), { openColorSampler() }),
      ("", nil),  // 分隔符
      (
        String(localized: "general.visit_website"),
        {
          NSWorkspace.shared.open(Constants.websiteURL)
        }
      ),
      (
        String(localized: "general.send_feedback"),
        {
          NSWorkspace.shared.open(Constants.supportEmailURL)
        }
      ),
      (
        String(format: String(localized: "general.about_app"), Constants.appName),
        {
          NSApp.activate(ignoringOtherApps: true)
          NSApp.orderFrontStandardAboutPanel(nil)
        }
      ),
      ("", nil),  // 分隔符
      (String(format: String(localized: "menu.quit_app"), Constants.appName), { NSApp.terminate(nil) }),
    ]

    // 添加菜单项
    for (title, action) in menuItems {
      if title.isEmpty {
        menu.addItem(NSMenuItem.separator())
      } else {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        if let action = action {
          item.representedObject = action
          item.target = MenuActionHandler.shared
          item.action = #selector(MenuActionHandler.handleAction(_:))
        }
        menu.addItem(item)
      }
    }

    // 显示菜单
    let contentViewFrame = contentView.frame
    let menuPoint = CGPoint(
      x: contentViewFrame.width - menu.size.width - 8,
      y: contentViewFrame.height - 8 - 36 - 8
    )
    menu.popUp(positioning: nil, at: menuPoint, in: contentView)
  }

  private func openUsageWindow() {
    WindowPresenter.showWindow(id: "statistics") {
      openWindow(id: "statistics")
    }
  }

  private func openColorSampler() {
    Task { @MainActor in
      Services.shared.colorSamplerService.pickColorFromScreen()
    }
  }

  @objc private class MenuActionHandler: NSObject {
    static let shared = MenuActionHandler()

    @objc func handleAction(_ sender: NSMenuItem) {
      guard let action = sender.representedObject as? () -> Void else { return }
      Services.shared.mainWindowManager.hide()
      action()
    }
  }
}
