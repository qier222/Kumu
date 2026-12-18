import AppKit
import Logging

final class MainWindowClickOutsideMonitor {
  private let logger = Logger(label: Constants.loggerLabel("service.click-outside-monitor"))
  private var outsideClickMonitor: Any?
  private var localClickMonitor: Any?

  weak var mainWindowManager: MainWindowManager?

  deinit {
    stop()
  }

  // Determine whether the current mouse location is inside any popover or context menu window
  // (e.g. Emoji picker or NSMenu).
  private func isMouseInPopoverWindow(screenPoint: NSPoint) -> Bool {
    for window in NSApp.windows where window.isVisible {
      let className = String(describing: type(of: window))
      if (className.contains("Popover") || className.contains("Menu"))
        && window.frame.contains(screenPoint)
      {
        return true
      }
    }
    return false
  }

  func start() {
    // Global mouse clicks: hide main panel when clicking outside of it,
    // but ignore clicks inside popover windows (e.g. Emoji picker).
    if outsideClickMonitor == nil {
      outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
        matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
      ) { [weak self] _ in
        guard let self = self else { return }
        let wnd = self.mainWindowManager?.window
        guard let wnd, wnd.isVisible else { return }
        let point = NSEvent.mouseLocation
        if !wnd.frame.contains(point) {
          // If clicking inside a popover, do not hide the main window.
          if self.isMouseInPopoverWindow(screenPoint: point) { return }
          self.mainWindowManager?.hide(animated: true)
        }
      }
      logger.info("🖱️ Installed global click monitor")
    }

    // Local mouse clicks: hide when clicking other app windows, but ignore popovers.
    if localClickMonitor == nil {
      localClickMonitor = NSEvent.addLocalMonitorForEvents(
        matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
      ) { [weak self] event in
        guard let self = self else { return event }
        let wnd = self.mainWindowManager?.window
        if let wnd, wnd.isVisible {
          let point = NSEvent.mouseLocation
          if !wnd.frame.contains(point) {
            if self.isMouseInPopoverWindow(screenPoint: point) { return event }
            self.mainWindowManager?.hide(animated: true)
          }
        }
        return event
      }
      logger.info("🖱️ Installed local click monitor")
    }
  }

  func stop() {
    if let outsideClickMonitor {
      NSEvent.removeMonitor(outsideClickMonitor)
      self.outsideClickMonitor = nil
      logger.info("🧹 Removed global click monitor")
    }
    if let localClickMonitor {
      NSEvent.removeMonitor(localClickMonitor)
      self.localClickMonitor = nil
      logger.info("🧹 Removed local click monitor")
    }
  }
}
