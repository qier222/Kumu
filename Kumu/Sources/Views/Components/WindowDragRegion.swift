import AppKit
import SwiftUI

struct WindowDragRegion: NSViewRepresentable {
  func makeNSView(context: Context) -> NSView {
    WindowDragRegionView()
  }

  func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class WindowDragRegionView: NSView {
  override var mouseDownCanMoveWindow: Bool {
    false
  }

  override func mouseDown(with event: NSEvent) {
    window?.performDrag(with: event)
  }
}
