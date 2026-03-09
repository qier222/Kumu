import AppKit

class NonactivatingPanel: NSPanel {
  /// 控制是否允许窗口成为焦点窗口，默认为 true
  private var allowsKeyWindow: Bool = true

  /// 记录显示窗口前的活跃应用，用于粘贴时恢复
  private var previousActiveAppBeforeShow: NSRunningApplication?

  /// 记录粘贴前的活跃应用，用于粘贴后恢复
  private var previousActiveAppBeforePaste: NSRunningApplication?

  override var canBecomeKey: Bool {
    return allowsKeyWindow
  }

  override var canBecomeMain: Bool {
    return false
  }

  /// 记录当前活跃应用并启用窗口焦点（MainWindow 显示时调用）
  func recordActiveAppAndEnableKeyWindow() {
    // 记录显示窗口前的活跃应用
    previousActiveAppBeforeShow = NSWorkspace.shared.frontmostApplication
    allowsKeyWindow = true
  }

  /// 禁用窗口焦点用于粘贴操作
  func disableKeyWindowForPaste() {
    // 记录粘贴前的活跃应用（通常是 Clipo 自己）
    previousActiveAppBeforePaste = NSWorkspace.shared.frontmostApplication
    allowsKeyWindow = false
  }

  /// 恢复到粘贴目标应用
  func focusOnPasteTargetApp() {
    // 恢复到显示窗口前的应用（真正的粘贴目标）
    if let targetApp = previousActiveAppBeforeShow {
      targetApp.activate(options: [])
    }
  }

  /// 获取本次粘贴的目标应用
  func getPasteTargetApp() -> NSRunningApplication? {
    previousActiveAppBeforeShow
  }

  /// 粘贴完成后恢复窗口焦点状态
  func restoreKeyWindowAfterPaste() {
    allowsKeyWindow = true
    // 清理记录的应用
    previousActiveAppBeforeShow = nil
    previousActiveAppBeforePaste = nil
  }
}
