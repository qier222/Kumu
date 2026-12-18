import XCTest

@testable import Kumu

final class ClipRecordSourceTests: XCTestCase {
  func testUniversalClipboardSourceUsesInternalBundleId() {
    XCTAssertEqual(ClipRecordSource.universalClipboard.name, Constants.universalClipboardSourceName)
    XCTAssertEqual(
      ClipRecordSource.universalClipboard.bundleId,
      Constants.universalClipboardBundleIdentifier
    )
  }
}
