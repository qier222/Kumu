import AppKit
import SwiftUI

struct RightMouseDownMonitor: NSViewRepresentable {
  let onRightMouseDown: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(onRightMouseDown: onRightMouseDown)
  }

  func makeNSView(context: Context) -> PassthroughView {
    let view = PassthroughView()
    context.coordinator.view = view
    context.coordinator.installMonitorIfNeeded()
    return view
  }

  func updateNSView(_ nsView: PassthroughView, context: Context) {
    context.coordinator.view = nsView
    context.coordinator.onRightMouseDown = onRightMouseDown
    context.coordinator.installMonitorIfNeeded()
  }

  static func dismantleNSView(_ nsView: PassthroughView, coordinator: Coordinator) {
    coordinator.removeMonitor()
    coordinator.view = nil
  }
}

extension RightMouseDownMonitor {
  final class Coordinator {
    weak var view: PassthroughView?
    var onRightMouseDown: () -> Void
    private var monitor: Any?

    init(onRightMouseDown: @escaping () -> Void) {
      self.onRightMouseDown = onRightMouseDown
    }

    func installMonitorIfNeeded() {
      guard monitor == nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: .rightMouseDown) { [weak self] event in
        self?.handle(event)
        return event
      }
    }

    func removeMonitor() {
      guard let monitor else { return }
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }

    private func handle(_ event: NSEvent) {
      guard
        let view,
        let window = view.window,
        event.window === window,
        !view.isHidden,
        view.superview != nil
      else {
        return
      }

      let location = view.convert(event.locationInWindow, from: nil)
      guard view.bounds.contains(location) else { return }
      onRightMouseDown()
    }
  }

  final class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
      nil
    }
  }
}
