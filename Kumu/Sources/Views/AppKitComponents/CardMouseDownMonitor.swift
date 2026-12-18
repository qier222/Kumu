import AppKit
import SwiftUI

struct CardMouseDownMonitor: NSViewRepresentable {
  let onLeftMouseDown: (Int) -> Void
  let onRightMouseDown: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(onLeftMouseDown: onLeftMouseDown, onRightMouseDown: onRightMouseDown)
  }

  func makeNSView(context: Context) -> PassthroughView {
    let view = PassthroughView()
    context.coordinator.view = view
    context.coordinator.installMonitorIfNeeded()
    return view
  }

  func updateNSView(_ nsView: PassthroughView, context: Context) {
    context.coordinator.view = nsView
    context.coordinator.onLeftMouseDown = onLeftMouseDown
    context.coordinator.onRightMouseDown = onRightMouseDown
    context.coordinator.installMonitorIfNeeded()
  }

  static func dismantleNSView(_ nsView: PassthroughView, coordinator: Coordinator) {
    coordinator.removeMonitor()
    coordinator.view = nil
  }
}

extension CardMouseDownMonitor {
  final class Coordinator {
    weak var view: PassthroughView?
    var onLeftMouseDown: (Int) -> Void
    var onRightMouseDown: () -> Void
    private var monitor: Any?

    init(onLeftMouseDown: @escaping (Int) -> Void, onRightMouseDown: @escaping () -> Void) {
      self.onLeftMouseDown = onLeftMouseDown
      self.onRightMouseDown = onRightMouseDown
    }

    deinit {
      removeMonitor()
    }

    func installMonitorIfNeeded() {
      guard monitor == nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
        [weak self] event in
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
      guard isEventInsideView(event) else { return }

      switch event.type {
      case .leftMouseDown:
        onLeftMouseDown(event.clickCount)
      case .rightMouseDown:
        onRightMouseDown()
      default:
        break
      }
    }

    private func isEventInsideView(_ event: NSEvent) -> Bool {
      guard
        let view,
        let window = view.window,
        event.window === window,
        !view.isHidden,
        view.superview != nil
      else {
        return false
      }

      let location = view.convert(event.locationInWindow, from: nil)
      return view.bounds.contains(location)
    }
  }

  final class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
      nil
    }
  }
}
