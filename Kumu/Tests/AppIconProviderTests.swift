import AppKit
import XCTest

@testable import Kumu

final class AppIconProviderTests: XCTestCase {
  func testUniversalClipboardIconLoadsICNSForInternalBundleId() {
    let icon = AppIconProvider.icon(forBundleId: Constants.universalClipboardBundleIdentifier)

    XCTAssertNotNil(icon)
    XCTAssertFalse(icon?.representations.isEmpty ?? true)
  }
}
