import AppKit
import ApplicationServices
import Logging
import PermissionFlow

final class AccessibilityPermissionService {
  enum PastePermissionChoice {
    case directPaste
    case copyToPasteboard
    case dismissed
  }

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
    requestPastePermissionChoice() == .directPaste
  }

  /// 让用户选择直接粘贴或仅复制到剪贴板。
  ///
  /// - Returns: 用户针对本次粘贴动作的选择。
  func requestPastePermissionChoice() -> PastePermissionChoice {
    guard !checkAccessibilityPermission() else {
      return .directPaste
    }

    logger.info("🔒 显示辅助功能权限引导弹窗")

    switch presentPastePermissionPrompt() {
    case .directPaste:
      logger.info("✅ 用户确认打开辅助功能授权引导")
      openAccessibilityPermissionFlow()
      return checkAccessibilityPermission() ? .directPaste : .dismissed
    case .copyToPasteboard:
      logger.info("📋 用户选择复制内容到剪贴板")
      return .copyToPasteboard
    case .dismissed:
      logger.info("❌ 用户关闭辅助功能权限引导弹窗")
      return .dismissed
    }
  }

  private func presentPastePermissionPrompt() -> PastePermissionChoice {
    guard Thread.isMainThread else {
      logger.error("辅助功能权限引导弹窗需要在主线程显示")
      return .dismissed
    }

    return MainActor.assumeIsolated {
      AccessibilityPermissionPromptPresenter().runModal()
    }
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
