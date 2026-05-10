import AppKit
import XCTest

@testable import Kumu

final class CatCompanionWindowPlacementTests: XCTestCase {
  private let visibleFrame = NSRect(x: 0, y: 0, width: 1440, height: 900)
  private let companionSize = NSSize(width: 32, height: 32)

  func test_defaultSizeUsesOneSpriteFrame() {
    XCTAssertEqual(CatCompanionWindowPlacement.defaultSize.width, 32)
    XCTAssertEqual(CatCompanionWindowPlacement.defaultSize.height, 32)
  }

  func test_bottomDockedMainWindow_placesCatAboveRightWithoutOverlap() {
    let parentFrame = NSRect(x: 320, y: 4, width: 520, height: 360)
    let frame = CatCompanionWindowPlacement.frame(
      parentFrame: parentFrame,
      visibleFrame: visibleFrame,
      companionSize: companionSize
    )

    XCTAssertEqual(
      frame.origin.x,
      parentFrame.maxX - CatCompanionWindowPlacement.rightInset - companionSize.width,
      accuracy: 0.001
    )
    XCTAssertEqual(frame.origin.y, parentFrame.maxY, accuracy: 0.001)
    XCTAssertFalse(frame.intersects(parentFrame))
    XCTAssertTrue(visibleFrame.contains(frame))
  }

  func test_bottomOffscreenFrame_keepsTargetXAndMovesBelowScreen() {
    let targetFrame = NSRect(x: 694, y: 366, width: 32, height: 32)
    let frame = CatCompanionWindowPlacement.bottomOffscreenFrame(
      targetFrame: targetFrame,
      screenFrame: visibleFrame
    )

    XCTAssertEqual(frame.origin.x, targetFrame.origin.x, accuracy: 0.001)
    XCTAssertEqual(frame.origin.y, visibleFrame.minY - targetFrame.height, accuracy: 0.001)
    XCTAssertEqual(frame.size, targetFrame.size)
  }

  func test_allMainWindowDockEdges_keepCatInsideVisibleFrame() {
    let parentFrames = [
      NSRect(x: 320, y: 4, width: 520, height: 360),
      NSRect(x: 320, y: 536, width: 520, height: 360),
      NSRect(x: 4, y: 4, width: 360, height: 860),
      NSRect(x: 1076, y: 4, width: 360, height: 860),
    ]

    for parentFrame in parentFrames {
      let frame = CatCompanionWindowPlacement.frame(
        parentFrame: parentFrame,
        visibleFrame: visibleFrame,
        companionSize: companionSize
      )

      XCTAssertTrue(visibleFrame.contains(frame), "\(frame) should stay inside \(visibleFrame)")
    }
  }

  func test_topSpaceInsufficient_clampsCatToVisibleTopEdge() {
    let parentFrame = NSRect(x: 320, y: 760, width: 520, height: 136)
    let frame = CatCompanionWindowPlacement.frame(
      parentFrame: parentFrame,
      visibleFrame: visibleFrame,
      companionSize: companionSize
    )

    XCTAssertEqual(frame.origin.y, visibleFrame.maxY - companionSize.height, accuracy: 0.001)
    XCTAssertEqual(
      frame.origin.x,
      parentFrame.maxX - CatCompanionWindowPlacement.rightInset - companionSize.width,
      accuracy: 0.001
    )
    XCTAssertTrue(visibleFrame.contains(frame))
  }
}
