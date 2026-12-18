import XCTest

@testable import Kumu

final class CatCompanionVariantTests: XCTestCase {
  func test_defaultVariant_isOrange() {
    XCTAssertEqual(CatCompanionVariant.defaultVariant, .orange)
  }

  func test_catCompanionPreferenceTabIsAlwaysAvailable() {
    XCTAssertTrue(PreferenceTab.allCases.contains(.catCompanion))
    XCTAssertEqual(PreferenceTab.catCompanion.title, L10n.shared["prefs.cat_companion"])
  }

  func test_allVariantsHaveNamesAndResources() {
    XCTAssertEqual(CatCompanionVariant.allCases.count, 4)

    for variant in CatCompanionVariant.allCases {
      XCTAssertFalse(variant.resourceName.isEmpty)
      XCTAssertFalse(variant.spriteSheetID.isEmpty)
      XCTAssertFalse(variant.chineseName.isEmpty)
      XCTAssertFalse(variant.englishName.isEmpty)
    }
  }

  func test_variantsMatchSpriteCatalogSheets() {
    let sheetIDs = Set(CatSpriteCatalog.sheets.map(\.id))

    for variant in CatCompanionVariant.allCases {
      XCTAssertTrue(
        sheetIDs.contains(variant.spriteSheetID),
        "\(variant.rawValue) should map to an existing sprite sheet"
      )
    }
  }

  func test_displayNameUsesChineseOnlyForChineseLanguage() {
    XCTAssertEqual(CatCompanionVariant.orange.displayName(languageCode: "zh"), "皮皮")
    XCTAssertEqual(CatCompanionVariant.white.displayName(languageCode: "zh"), "米粒")
    XCTAssertEqual(CatCompanionVariant.cream.displayName(languageCode: "en"), "Toffee")
    XCTAssertEqual(CatCompanionVariant.grey.displayName(languageCode: "de"), "Ash")
  }

  func test_companionAnimationUsesMainWindowFrameDuration() {
    guard
      let idleBlinkAction = CatSpriteCatalog.actions.first(where: {
        $0.id == CatSpriteCatalog.idleBlinkActionID
      })
    else {
      XCTFail("idle blink action should exist")
      return
    }

    let frameDuration = CatSpriteCatalog.effectiveFrameDuration(
      frameDuration: idleBlinkAction.frameDuration,
      speedMultiplier: CatSpriteCatalog.companionSpeedMultiplier
    )

    XCTAssertEqual(CatSpriteCatalog.companionSpeedMultiplier, 0.5)
    XCTAssertEqual(frameDuration, 0.24, accuracy: 0.0001)
  }

  func test_randomCompanionActionsExcludeIdleActions() {
    for variant in CatCompanionVariant.allCases {
      let actionIDs = CatCompanionActionSelection.availableActionIDs(for: variant)

      XCTAssertFalse(actionIDs.isEmpty)
      XCTAssertFalse(actionIDs.contains(CatSpriteCatalog.idleActionID))
      XCTAssertFalse(actionIDs.contains(CatSpriteCatalog.idleBlinkActionID))
    }
  }

  func test_randomCompanionActionAvoidsImmediateRepeatWhenPossible() {
    for variant in CatCompanionVariant.allCases {
      let previousActionID = CatCompanionActionSelection.availableActionIDs(for: variant)[0]
      let nextActionID = CatCompanionActionSelection.randomActionID(
        for: variant,
        excluding: previousActionID
      )

      XCTAssertNotEqual(nextActionID, previousActionID)
    }
  }
}
