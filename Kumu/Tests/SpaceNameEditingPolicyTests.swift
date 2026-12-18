import XCTest

@testable import Kumu

final class SpaceNameEditingPolicyTests: XCTestCase {
  func testFocusLossWhileEmojiPickerIsPresentedDoesNotSaveName() {
    XCTAssertFalse(
      SpaceNameEditingPolicy.shouldSaveAfterFocusChange(
        isEditing: true,
        isFocused: false,
        isEmojiPickerPresented: true
      )
    )
  }

  func testFocusLossWithoutEmojiPickerSavesName() {
    XCTAssertTrue(
      SpaceNameEditingPolicy.shouldSaveAfterFocusChange(
        isEditing: true,
        isFocused: false,
        isEmojiPickerPresented: false
      )
    )
  }

  func testReturnKeyWhileIMEHasMarkedTextDoesNotSaveName() {
    XCTAssertFalse(
      SpaceNameEditingPolicy.shouldSaveAfterReturnKey(hasMarkedText: true)
    )
  }

  func testReturnKeyWithoutMarkedTextSavesName() {
    XCTAssertTrue(
      SpaceNameEditingPolicy.shouldSaveAfterReturnKey(hasMarkedText: false)
    )
  }

  func testDeferredOutsideClickThatOpenedEmojiPickerDoesNotSaveName() {
    XCTAssertFalse(
      SpaceNameEditingPolicy.shouldSaveAfterDeferredOutsideClick(
        isEmojiPickerPresented: true,
        isInsideEmojiHitRegion: false
      )
    )
  }

  func testDeferredOutsideClickInsideEmojiHitRegionDoesNotSaveNameBeforePickerStatePropagates() {
    XCTAssertFalse(
      SpaceNameEditingPolicy.shouldSaveAfterDeferredOutsideClick(
        isEmojiPickerPresented: false,
        isInsideEmojiHitRegion: true
      )
    )
  }

  func testDeferredOutsideClickWithoutEmojiPickerSavesName() {
    XCTAssertTrue(
      SpaceNameEditingPolicy.shouldSaveAfterDeferredOutsideClick(
        isEmojiPickerPresented: false,
        isInsideEmojiHitRegion: false
      )
    )
  }
}
