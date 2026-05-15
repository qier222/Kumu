import Defaults
import XCTest

@testable import Kumu

final class CardContentPresentationTests: XCTestCase {
  func testCardContentEdgeFadeDefaultsToDisabled() {
    XCTAssertFalse(Defaults.Keys.enableCardContentEdgeFade.defaultValue)
  }

  func testFixedPresentationIsUsedWhenEdgeFadeIsDisabled() {
    XCTAssertEqual(CardContentPresentation.presentation(edgeFadeEnabled: false), .fixed)
  }

  func testScrollEdgeFadePresentationIsUsedWhenEdgeFadeIsEnabled() {
    XCTAssertEqual(CardContentPresentation.presentation(edgeFadeEnabled: true), .scrollEdgeFade)
  }

  func testPreviewContentHeightLeavesRoomForCardBottomView() {
    XCTAssertEqual(
      CardPreviewLayout.contentHeight,
      UISizes.CardSize.height - UISizes.CardBottomViewHeight
    )
  }

  func testFixedRichTextBackgroundDoesNotCoverCardBottomView() {
    XCTAssertFalse(CardPreviewLayout.richTextBackgroundCoversFooter(for: .fixed))
  }

  func testScrollEdgeFadeRichTextBackgroundCoversCardBottomView() {
    XCTAssertTrue(CardPreviewLayout.richTextBackgroundCoversFooter(for: .scrollEdgeFade))
  }

  func testFixedRichTextContentHasNoBottomCornerRadius() {
    XCTAssertEqual(
      CardPreviewLayout.richTextContentBottomCornerRadius(for: .fixed),
      0
    )
  }

  func testFixedRichTextFooterFollowsSystemColorScheme() {
    XCTAssertFalse(CardPreviewLayout.richTextFooterUsesPayloadColorScheme(for: .fixed))
  }

  func testScrollEdgeFadeRichTextFooterUsesPayloadColorScheme() {
    XCTAssertTrue(CardPreviewLayout.richTextFooterUsesPayloadColorScheme(for: .scrollEdgeFade))
  }
}
