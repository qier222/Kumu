import AppKit
import XCTest

@testable import Kumu

final class AppKitClipRecordListDragPolicyTests: XCTestCase {
  func testMovementBelowThresholdDoesNotBeginDrag() {
    XCTAssertFalse(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: NSPoint(x: 20, y: 20),
        to: NSPoint(x: 25, y: 20)
      )
    )
  }

  func testMovementAtThresholdBeginsDrag() {
    XCTAssertTrue(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: NSPoint(x: 20, y: 20),
        to: NSPoint(x: 26, y: 20)
      )
    )
  }

  func testDiagonalMovementUsesTotalDistance() {
    XCTAssertTrue(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: NSPoint(x: 20, y: 20),
        to: NSPoint(x: 25, y: 24)
      )
    )
  }

  func testMissingMouseDownLocationDoesNotBeginDrag() {
    XCTAssertFalse(
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: nil,
        to: NSPoint(x: 26, y: 20)
      )
    )
  }
}
