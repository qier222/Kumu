import AppKit

class NonactivatingPanel: NSPanel {
  override var canBecomeKey: Bool {
    return true
  }

  override var canBecomeMain: Bool {
    return false
  }
}
