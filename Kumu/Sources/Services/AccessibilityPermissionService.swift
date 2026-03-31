import AppKit
import ApplicationServices
import Logging

final class AccessibilityPermissionService {
  private let logger = Logger(label: Constants.loggerLabel("accessibility-permission"))

  static let shared = AccessibilityPermissionService()

  /// 检查是否有辅助功能权限
  func checkAccessibilityPermission() -> Bool {
    return AXIsProcessTrusted()
  }

  /// 显示辅助功能权限请求弹窗
  func showAccessibilityPermissionAlert() {
    logger.info("🔒 显示辅助功能权限请求弹窗")

    let alert = NSAlert()
    alert.messageText = "Accessibility Permission Required"
    alert.informativeText =
      "\(Constants.appName) needs accessibility permission to paste content into other applications.\n\nTo grant permission:\n1. Click \"Open System Settings\"\n2. Go to Privacy & Security → Accessibility\n3. Enable \(Constants.appName) in the list"
    alert.alertStyle = .warning
    alert.addButton(withTitle: "Open System Settings")
    alert.addButton(withTitle: "Cancel")

    // 设置弹窗图标
    if let appIcon = NSApp.applicationIconImage {
      alert.icon = appIcon
    }

    // 显示弹窗并处理用户选择
    let response = alert.runModal()

    if response == .alertFirstButtonReturn {
      // 用户点击了"Open System Settings"按钮
      logger.info("✅ 用户选择打开系统设置")
      openSystemAccessibilitySettings()
    } else {
      // 用户点击了"Cancel"按钮
      logger.info("❌ 用户取消授权")
    }
  }

  /// 打开系统设置的辅助功能页面
  private func openSystemAccessibilitySettings() {
    logger.info("🔧 正在打开系统设置的辅助功能页面")

    // 使用 NSWorkspace 打开系统设置的辅助功能页面
    let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    NSWorkspace.shared.open(url)
  }
}
