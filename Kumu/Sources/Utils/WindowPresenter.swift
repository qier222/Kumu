import AppKit
import Foundation

enum WindowPresenter {
  static func showWindow(id: String, openWindow: () -> Void) {
    NSApp.activate(ignoringOtherApps: true)

    if let existingWindow = NSApp.windows.first(where: { $0.identifier?.rawValue == id }) {
      existingWindow.makeKeyAndOrderFront(nil)
      return
    }

    openWindow()

    Task { @MainActor in
      NSApp.activate(ignoringOtherApps: true)
      NSApp.windows.first(where: { $0.identifier?.rawValue == id })?
        .makeKeyAndOrderFront(nil)
    }
  }
}
