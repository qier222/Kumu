import AppKit
import Logging
import SwiftData
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
  private let logger = Logger(label: Constants.loggerLabel("app-delegate"))
  var modelContainer: ModelContainer?
  private lazy var applicationIconActivationCoordinator = ApplicationIconActivationCoordinator(
    createMainWindowIfNeeded: {
      Services.shared.mainWindowManager.createIfNeeded()
    },
    showMainWindow: {
      Services.shared.mainWindowManager.show(animated: false)
    }
  )

  func applicationDidFinishLaunching(_: Notification) {
    logger.info("🚀 \(Constants.appName) 应用已启动")

    // Seed sample data on first launch
    if let modelContainer {
      let seeder = SeedDataService(modelContainer: modelContainer)
      Task {
        await seeder.seedIfNeeded()
      }
    }

    applicationIconActivationCoordinator.presentMainWindowAfterLaunch()

    // 设置菜单栏图标
    Services.shared.menuBarService.setup()

    // 根据普通窗口打开状态切换 Dock 图标
    Services.shared.dockIconVisibilityService.start()

    // 启动剪贴板监控
    Services.shared.pasteboardMonitor.startMonitoring()

    // 启动点击 MainWindow 外部时隐藏主面板的监控
    Services.shared.mainWindowClickOutsideMonitor.start()

    // 根据安装与领养状态延后显示捐赠弹窗，避免打断启动流程。
    PixelCatDonationPromptPresenter.shared.scheduleAutomaticPromptIfNeeded()

  }

  func applicationWillTerminate(_ notification: Notification) {
    Services.shared.pasteboardMonitor.stopMonitoring()
    Services.shared.globalShortcutsService.unregister()
    Services.shared.mainWindowClickOutsideMonitor.stop()
    Services.shared.dockIconVisibilityService.stop()
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  func applicationShouldHandleReopen(
    _ sender: NSApplication,
    hasVisibleWindows flag: Bool
  ) -> Bool {
    logger.info("🪟 用户重新打开应用，展示主面板")
    return applicationIconActivationCoordinator.presentMainWindowAfterReopen(
      hasVisibleWindows: flag
    )
  }
}
