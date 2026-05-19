import Defaults
import XCTest

@testable import Kumu

final class CardContentPresentationTests: XCTestCase {
  func testListScrollingPerformanceImprovementDefaultsToDisabled() {
    XCTAssertFalse(Defaults.Keys.improveListScrollingPerformance.defaultValue)
  }

  func testListScrollingPerformanceInfoPopoverHasLocalizedBody() {
    let previousLanguage = L10n.shared.language
    L10n.shared.language = "zh"
    defer { L10n.shared.language = previousLanguage }

    XCTAssertEqual(
      L10n.shared["prefs.improve_list_scrolling_performance_help"],
      "开启此选项后会禁用卡片的fade edge效果"
    )
  }

  func testFixedPresentationIsUsedWhenListScrollingPerformanceIsImproved() {
    XCTAssertEqual(
      CardContentPresentation.presentation(improvesListScrollingPerformance: true),
      .fixed
    )
  }

  func testScrollEdgeFadePresentationIsUsedWhenListScrollingPerformanceIsNotImproved() {
    XCTAssertEqual(
      CardContentPresentation.presentation(improvesListScrollingPerformance: false),
      .scrollEdgeFade
    )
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
