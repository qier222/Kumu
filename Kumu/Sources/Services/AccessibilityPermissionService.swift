import AppKit
import ApplicationServices
import Logging

final class AccessibilityPermissionService {
  private let logger = Logger(label: Constants.loggerLabel("accessibility-permission"))
  private let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String

  static let shared = AccessibilityPermissionService()

  /// 检查是否有辅助功能权限，并按需触发系统授权提示。
  ///
  /// - Parameter promptIfNeeded: 为 `true` 时，请求系统展示辅助功能授权提示。
  /// - Returns: 当前进程是否已经获得辅助功能权限。
  func checkAccessibilityPermission(promptIfNeeded: Bool = false) -> Bool {
    if promptIfNeeded {
      let options = [promptKey: true] as CFDictionary
      return AXIsProcessTrustedWithOptions(options)
    }

    return AXIsProcessTrusted()
  }

  /// 先展示应用内引导，再按需触发系统辅助功能授权提示。
  ///
  /// - Returns: 当前进程是否已经获得辅助功能权限。
  func requestAccessibilityPermission() -> Bool {
    guard !checkAccessibilityPermission() else {
      return true
    }

    logger.info("🔒 显示辅助功能权限引导弹窗")

    let alert = NSAlert()
    alert.messageText = String(
      format: String(localized: "accessibility.permission.title"),
      Constants.appName
    )
    alert.informativeText =
      String(
        format: String(localized: "accessibility.permission.message"),
        Constants.appName
      )
    alert.alertStyle = .warning
    alert.addButton(withTitle: String(localized: "accessibility.permission.grant"))
    alert.addButton(withTitle: String(localized: "general.cancel", defaultValue: "Cancel"))

    // 设置弹窗图标
    if let appIcon = NSApp.applicationIconImage {
      alert.icon = appIcon
    }

    // 显示弹窗并处理用户选择
    let response = alert.runModal()

    if response == .alertFirstButtonReturn {
      logger.info("✅ 用户确认触发系统辅助功能授权提示")
      return checkAccessibilityPermission(promptIfNeeded: true)
    }

    logger.info("❌ 用户取消授权")
    return false
  }
}
