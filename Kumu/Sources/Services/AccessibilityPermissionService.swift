import AppKit
import ApplicationServices
import CoreGraphics
import Logging

final class AccessibilityPermissionService {
  static let accessibilitySettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
  )!

  enum PastePermissionChoice: Equatable {
    case directPaste
    case copyToPasteboard
    case dismissed
  }

  struct PastePermissionAccess {
    let preflightPostEventAccess: () -> Bool
    let requestPostEventAccess: () -> Bool

    static let live = PastePermissionAccess(
      preflightPostEventAccess: {
        AXIsProcessTrusted() || CGPreflightPostEventAccess()
      },
      requestPostEventAccess: {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options) || CGPreflightPostEventAccess()
      }
    )
  }

  private let logger = Logger(label: Constants.loggerLabel("accessibility-permission"))
  private let permissionAccess: PastePermissionAccess
  private let pastePermissionPrompt: (() -> PastePermissionChoice)?
  private let permissionGuideOpener: (() -> Void)?

  static let shared = AccessibilityPermissionService()
  @MainActor private var activePreviewPresenter: AccessibilityPermissionPromptPresenter?

  init(
    permissionAccess: PastePermissionAccess = .live,
    pastePermissionPrompt: (() -> PastePermissionChoice)? = nil,
    permissionGuideOpener: (() -> Void)? = nil
  ) {
    self.permissionAccess = permissionAccess
    self.pastePermissionPrompt = pastePermissionPrompt
    self.permissionGuideOpener = permissionGuideOpener
  }

  /// 检查是否有直接粘贴所需的辅助功能权限，并按需触发系统授权提示。
  ///
  /// - Parameter promptIfNeeded: 为 `true` 时，请求系统展示辅助功能授权提示。
  /// - Returns: 当前进程是否已经获得直接粘贴所需的辅助功能权限。
  func checkAccessibilityPermission(promptIfNeeded: Bool = false) -> Bool {
    if promptIfNeeded {
      return permissionAccess.requestPostEventAccess()
    }

    return permissionAccess.preflightPostEventAccess()
  }

  /// 先展示应用内引导，再请求直接粘贴所需的辅助功能权限。
  ///
  /// - Returns: 当前进程是否已经获得直接粘贴所需的辅助功能权限。
  func requestAccessibilityPermission() -> Bool {
    requestPastePermissionChoice() == .directPaste
  }

  /// 引导用户开启辅助功能权限以直接粘贴，或选择仅复制到剪贴板。
  ///
  /// - Returns: 用户针对本次粘贴动作的选择。
  func requestPastePermissionChoice() -> PastePermissionChoice {
    guard !checkAccessibilityPermission() else {
      return .directPaste
    }

    logger.info("🔒 显示辅助功能权限引导弹窗")

    if let pastePermissionPrompt {
      switch pastePermissionPrompt() {
      case .directPaste:
        logger.info("✅ 用户确认请求辅助功能权限")
        if checkAccessibilityPermission(promptIfNeeded: true) {
          return .directPaste
        }

        openSystemAccessibilitySettings()
        return checkAccessibilityPermission() ? .directPaste : .dismissed
      case .copyToPasteboard:
        logger.info("📋 用户选择仅复制内容到剪贴板")
        return .copyToPasteboard
      case .dismissed:
        logger.info("❌ 用户关闭辅助功能权限引导弹窗")
        return .dismissed
      }
    }

    guard Thread.isMainThread else {
      logger.error("辅助功能权限引导弹窗需要在主线程显示")
      return .dismissed
    }

    let choice = MainActor.assumeIsolated {
      AccessibilityPermissionPromptPresenter().runModal(
        checkPermission: { [weak self] in
          self?.checkAccessibilityPermission() ?? false
        },
        requestSystemPrompt: { [weak self] in
          self?.checkAccessibilityPermission(promptIfNeeded: true) ?? false
        },
        openSystemSettings: { [weak self] in
          self?.openSystemAccessibilitySettings()
        }
      )
    }

    switch choice {
    case .directPaste:
      logger.info("✅ 已检测到辅助功能权限开启")
    case .copyToPasteboard:
      logger.info("📋 用户选择仅复制内容到剪贴板")
    case .dismissed:
      logger.info("❌ 用户关闭辅助功能权限引导弹窗")
    }

    return choice
  }

  /// 直接打开 macOS 系统设置 → 隐私与安全性 → 辅助功能。
  func openSystemAccessibilitySettings() {
    if let permissionGuideOpener {
      permissionGuideOpener()
      return
    }

    logger.info("🔧 打开系统设置 → 隐私与安全性 → 辅助功能")
    NSWorkspace.shared.open(Self.accessibilitySettingsURL)
  }

  /// 调试用：强制以非模态方式预览辅助功能权限引导弹窗，即使当前已授予权限。
  @MainActor
  func presentPermissionPromptPreview(initialGranted: Bool = false) {
    let presenter = activePreviewPresenter ?? AccessibilityPermissionPromptPresenter()
    activePreviewPresenter = presenter
    presenter.presentPreview(
      initialGranted: initialGranted,
      openSystemSettings: { [weak self] in
        self?.openSystemAccessibilitySettings()
      },
      onClose: { [weak self] in
        self?.activePreviewPresenter = nil
      }
    )
  }
}
