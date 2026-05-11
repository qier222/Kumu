import AppKit
import ApplicationServices
import Logging
import PermissionFlow

final class AccessibilityPermissionService {
  private let logger = Logger(label: Constants.loggerLabel("accessibility-permission"))
  private let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String

  static let shared = AccessibilityPermissionService()
  @MainActor private static var activePermissionFlowController: PermissionFlowController?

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

  /// 先展示应用内引导，再打开 PermissionFlow 辅助功能授权流程。
  ///
  /// - Returns: 当前进程是否已经获得辅助功能权限。
  func requestAccessibilityPermission() -> Bool {
    guard !checkAccessibilityPermission() else {
      return true
    }

    logger.info("🔒 显示辅助功能权限引导弹窗")

    let alert = NSAlert()
    alert.messageText = String(
      format: L10n.shared["accessibility.permission.title"],
      Constants.appName
    )
    alert.informativeText =
      String(
        format: L10n.shared["accessibility.permission.message"],
        Constants.appName
      )
    alert.alertStyle = .warning
    alert.addButton(withTitle: L10n.shared["accessibility.permission.grant"])
    alert.addButton(withTitle: L10n.shared["general.cancel"])

    // 设置弹窗图标
    if let appIcon = NSApp.applicationIconImage {
      alert.icon = appIcon
    }

    // 显示弹窗并处理用户选择
    let response = alert.runModal()

    if response == .alertFirstButtonReturn {
      logger.info("✅ 用户确认打开辅助功能授权引导")
      openAccessibilityPermissionFlow()
      return checkAccessibilityPermission()
    }

    logger.info("❌ 用户取消授权")
    return false
  }

  private func openAccessibilityPermissionFlow() {
    let appURL = Bundle.main.bundleURL
    let localeIdentifier = L10n.shared.effectiveLanguage

    if Thread.isMainThread {
      MainActor.assumeIsolated {
        Self.presentAccessibilityPermissionFlow(appURL: appURL, localeIdentifier: localeIdentifier)
      }
      return
    }

    Task { @MainActor in
      Self.presentAccessibilityPermissionFlow(appURL: appURL, localeIdentifier: localeIdentifier)
    }
  }

  @MainActor
  private static func presentAccessibilityPermissionFlow(appURL: URL, localeIdentifier: String) {
    let mouseLocation = NSEvent.mouseLocation
    let sourceFrame = CGRect(
      x: mouseLocation.x - 16,
      y: mouseLocation.y - 16,
      width: 32,
      height: 32
    )
    let permissionFlowController = PermissionFlow.makeController(
      configuration: .init(
        requiredAppURLs: [appURL],
        promptForAccessibilityTrust: false,
        localeIdentifier: localeIdentifier
      )
    )
    activePermissionFlowController = permissionFlowController

    permissionFlowController.authorize(
      pane: .accessibility,
      suggestedAppURLs: [appURL],
      sourceFrameInScreen: sourceFrame
    )
  }
}
