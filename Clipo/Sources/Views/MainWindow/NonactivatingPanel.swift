import AppKit

class NonactivatingPanel: NSPanel {
  override var canBecomeKey: Bool {
    return false
  }

  override var canBecomeMain: Bool {
    return false
  }
}
