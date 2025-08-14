import AppKit
import Logging

final class MainWindowClickOutsideMonitor {
  private let logger = Logger(label: "com.getclipo.main-window.click-outside-monitor")
  private var outsideClickMonitor: Any?
  private var localClickMonitor: Any?

  weak var mainWindowManager: MainWindowManager?

  init() {
    start()
  }

  func start() {
    // 全局鼠标点击：点击主面板外部时隐藏
    if outsideClickMonitor == nil {
      outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
        matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
      ) { [weak self] _ in
        guard let self = self else { return }
        let wnd = self.mainWindowManager?.window
        guard let wnd, wnd.isVisible else { return }
        let point = NSEvent.mouseLocation
        if !wnd.frame.contains(point) {
          mainWindowManager?.hide(animated: true)
        }
      }
      logger.info("🖱️ 已安装外部点击监控")
    }

    // 本地鼠标点击：点击应用内其他窗口（例如偏好设置）时隐藏主面板
    if localClickMonitor == nil {
      localClickMonitor = NSEvent.addLocalMonitorForEvents(
        matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
      ) { [weak self] event in
        guard let self = self else { return event }
        let wnd = self.mainWindowManager?.window
        if let wnd, wnd.isVisible {
          let point = NSEvent.mouseLocation
          if !wnd.frame.contains(point) {
            mainWindowManager?.hide(animated: true)
          }
        }
        return event
      }
      logger.info("🖱️ 已安装本地点击监控")
    }
  }

  func stop() {
    if let outsideClickMonitor {
      NSEvent.removeMonitor(outsideClickMonitor)
      self.outsideClickMonitor = nil
      logger.info("🧹 已移除外部点击监控")
    }
    if let localClickMonitor {
      NSEvent.removeMonitor(localClickMonitor)
      self.localClickMonitor = nil
      logger.info("🧹 已移除本地点击监控")
    }
  }
}
