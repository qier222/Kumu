import AppKit

enum CrossApplicationOverlayPanelPolicy {
  /// Must stay below `CGWindowLevelForKey(.draggingWindow)` (500) so CoreDrag can render
  /// the drag image above the panel and deliver `NSDraggingDestination` events to tabs,
  /// and below `.popUpMenu` (101) so native `NSMenu` context menus render above the panel.
  static let panelLevel: NSWindow.Level = .statusBar

  static func apply(to panel: NSPanel) {
    panel.isFloatingPanel = true
    panel.hidesOnDeactivate = false
    panel.level = panelLevel
    panel.collectionBehavior = [
      .canJoinAllApplications,
      .canJoinAllSpaces,
      .stationary,
      .fullScreenAuxiliary
    ]
  }
}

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

  /// 在不激活 Kumu 的情况下，将面板显示到当前前台应用之上并接收键盘事件。
  func showOverActiveApplication() {
    orderFrontRegardless()
    makeKey()
  }

  /// 记录当前活跃应用并启用窗口焦点（MainWindow 显示时调用）
  func recordActiveAppAndEnableKeyWindow() {
    // 记录显示窗口前的活跃应用
    previousActiveAppBeforeShow = NSWorkspace.shared.frontmostApplication
    allowsKeyWindow = true
  }

  /// 禁用窗口焦点用于粘贴操作
  func disableKeyWindowForPaste() {
    // 记录粘贴前的活跃应用（通常是 Kumu 自己）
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
