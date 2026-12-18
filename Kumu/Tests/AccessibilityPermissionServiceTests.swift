import XCTest

@testable import Kumu

final class AccessibilityPermissionServiceTests: XCTestCase {

  func testCheckAccessibilityPermissionPreflightsPostEventAccessWithoutPrompting() {
    var preflightCalls = 0
    var requestCalls = 0
    let sut = AccessibilityPermissionService(
      permissionAccess: .init(
        preflightPostEventAccess: {
          preflightCalls += 1
          return true
        },
        requestPostEventAccess: {
          requestCalls += 1
          return false
        }
      )
    )

    XCTAssertTrue(sut.checkAccessibilityPermission())
    XCTAssertEqual(preflightCalls, 1)
    XCTAssertEqual(requestCalls, 0)
  }

  func testCheckAccessibilityPermissionRequestsPostEventAccessWhenPrompting() {
    var preflightCalls = 0
    var requestCalls = 0
    let sut = AccessibilityPermissionService(
      permissionAccess: .init(
        preflightPostEventAccess: {
          preflightCalls += 1
          return false
        },
        requestPostEventAccess: {
          requestCalls += 1
          return true
        }
      )
    )

    XCTAssertTrue(sut.checkAccessibilityPermission(promptIfNeeded: true))
    XCTAssertEqual(preflightCalls, 0)
    XCTAssertEqual(requestCalls, 1)
  }

  func testDirectPasteChoiceRequestsPostEventAccessAfterUserChoosesDirectPaste() {
    var requestCalls = 0
    var didOpenPermissionGuide = false
    let sut = AccessibilityPermissionService(
      permissionAccess: .init(
        preflightPostEventAccess: { false },
        requestPostEventAccess: {
          requestCalls += 1
          return true
        }
      ),
      pastePermissionPrompt: { .directPaste },
      permissionGuideOpener: { didOpenPermissionGuide = true }
    )

    XCTAssertEqual(sut.requestPastePermissionChoice(), .directPaste)
    XCTAssertEqual(requestCalls, 1)
    XCTAssertFalse(didOpenPermissionGuide)
  }

  func testDirectPasteChoiceOpensPermissionGuideWhenPostEventRequestIsDenied() {
    var requestCalls = 0
    var didOpenPermissionGuide = false
    let sut = AccessibilityPermissionService(
      permissionAccess: .init(
        preflightPostEventAccess: { false },
        requestPostEventAccess: {
          requestCalls += 1
          return false
        }
      ),
      pastePermissionPrompt: { .directPaste },
      permissionGuideOpener: { didOpenPermissionGuide = true }
    )

    XCTAssertEqual(sut.requestPastePermissionChoice(), .dismissed)
    XCTAssertEqual(requestCalls, 1)
    XCTAssertTrue(didOpenPermissionGuide)
  }

  func testAccessibilitySettingsURLPointsToPrivacyAccessibilityPane() {
    XCTAssertEqual(
      AccessibilityPermissionService.accessibilitySettingsURL.absoluteString,
      "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )
  }

  func testPermissionPromptCopyExplainsStepsAndRestartHint() {
    let previousLanguage = L10n.shared.language
    defer { L10n.shared.language = previousLanguage }

    L10n.shared.language = "en"
    XCTAssertEqual(L10n.shared["accessibility.permission.title"], "Enable Accessibility Permission")
    XCTAssertTrue(
      L10n.shared["accessibility.permission.step2"].contains("Privacy & Security → Accessibility")
    )
    let englishRestartHint = String(
      format: L10n.shared["accessibility.permission.restart_hint"],
      "Kumu"
    )
    XCTAssertTrue(englishRestartHint.contains("quit and reopen Kumu"))

    L10n.shared.language = "zh"
    XCTAssertEqual(L10n.shared["accessibility.permission.title"], "开启辅助功能权限")
    XCTAssertTrue(
      L10n.shared["accessibility.permission.step2"].contains("隐私与安全性")
    )
    XCTAssertTrue(
      L10n.shared["accessibility.permission.step2"].contains("辅助功能")
    )
    let chineseRestartHint = String(
      format: L10n.shared["accessibility.permission.restart_hint"],
      "Kumu"
    )
    XCTAssertTrue(chineseRestartHint.contains("退出并重新打开 Kumu"))
  }
}
