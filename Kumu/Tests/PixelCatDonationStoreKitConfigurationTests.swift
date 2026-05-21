import Defaults
import StoreKit
import StoreKitTest
import XCTest

@testable import Kumu

final class PixelCatDonationStoreKitConfigurationTests: XCTestCase {
  @MainActor
  func test_backgroundProductLoadDoesNotExposeUnavailableProductAsPromptError() async {
    let store = PixelCatDonationStore(
      productLoader: { _ in [] },
      observesTransactions: false
    )

    await store.loadProductIfNeeded()

    XCTAssertNil(store.product)
    XCTAssertNil(store.errorMessage)
  }

  @MainActor
  func test_purchaseShowsUnavailableErrorWhenProductIsMissing() async {
    let store = PixelCatDonationStore(
      productLoader: { _ in [] },
      observesTransactions: false
    )

    let purchased = await store.purchase()

    XCTAssertFalse(purchased)
    XCTAssertEqual(
      store.errorMessage,
      PixelCatDonationStoreError.productUnavailable.localizedDescription
    )
  }

  @MainActor
  func test_purchaseWaitsForInFlightProductLoadBeforeReportingUnavailable() async {
    let loadStarted = expectation(description: "product load started")
    let purchaseFinished = expectation(description: "purchase finished before load resolved")
    purchaseFinished.isInverted = true
    let gate = ProductLoadGate(startedExpectation: loadStarted)
    let store = PixelCatDonationStore(
      productLoader: { _ in
        await gate.load()
      },
      observesTransactions: false
    )

    let preloadTask = Task {
      await store.loadProductIfNeeded()
    }

    await fulfillment(of: [loadStarted], timeout: 1.0)

    let purchaseTask = Task {
      let purchased = await store.purchase()
      purchaseFinished.fulfill()
      return purchased
    }

    await fulfillment(of: [purchaseFinished], timeout: 0.1)
    XCTAssertNil(store.errorMessage)

    gate.resume(with: [])

    let purchased = await purchaseTask.value
    await preloadTask.value

    XCTAssertFalse(purchased)
    XCTAssertEqual(
      store.errorMessage,
      PixelCatDonationStoreError.productUnavailable.localizedDescription
    )
  }

  func test_debugStoreKitConfigurationContainsPixelCatProduct() throws {
    let configuration = try loadDebugStoreKitConfiguration()
    let products = try XCTUnwrap(configuration["products"] as? [[String: Any]])
    let product = try XCTUnwrap(
      products.first { product in
        product["productID"] as? String == PixelCatDonationProduct.productID
      })

    XCTAssertEqual(product["referenceName"] as? String, PixelCatDonationProduct.displayName)
    XCTAssertEqual(product["type"] as? String, "NonConsumable")
    XCTAssertEqual(product["displayPrice"] as? String, "4.99")
  }

  func test_debugStoreKitConfigurationCanLoadPixelCatProductThroughStoreKit() async throws {
    let session = try SKTestSession(contentsOf: debugStoreKitConfigurationURL())
    session.clearTransactions()

    let products = try await Product.products(for: [PixelCatDonationProduct.productID])

    XCTAssertEqual(products.map(\.id), [PixelCatDonationProduct.productID])
  }

  @MainActor
  func test_debugStoreKitConfigurationLetsDonationStoreLoadPixelCatProduct() async {
    DebugStoreKitBootstrap.activateIfNeeded()

    await PixelCatDonationStore.shared.loadProductIfNeeded()

    XCTAssertEqual(PixelCatDonationStore.shared.product?.id, PixelCatDonationProduct.productID)
    XCTAssertNil(PixelCatDonationStore.shared.errorMessage)
  }

  @MainActor
  func test_successfulPixelCatPurchaseEnablesCatCompanion() async throws {
    let session = try SKTestSession(contentsOf: debugStoreKitConfigurationURL())
    session.disableDialogs = true
    session.clearTransactions()

    let previousHasAdoptedPixelCat = Defaults[.hasAdoptedPixelCat]
    let previousShowCatCompanion = Defaults[.showCatCompanion]
    let previousLastPromptAt = Defaults[.pixelCatDonationLastPromptAt]
    defer {
      Defaults[.hasAdoptedPixelCat] = previousHasAdoptedPixelCat
      Defaults[.showCatCompanion] = previousShowCatCompanion
      Defaults[.pixelCatDonationLastPromptAt] = previousLastPromptAt
      session.clearTransactions()
    }

    Defaults[.hasAdoptedPixelCat] = false
    Defaults[.showCatCompanion] = false
    Defaults[.pixelCatDonationLastPromptAt] = Date()

    await PixelCatDonationStore.shared.loadProductIfNeeded()
    let purchased = await PixelCatDonationStore.shared.purchase()

    XCTAssertTrue(purchased)
    XCTAssertTrue(Defaults[.hasAdoptedPixelCat])
    XCTAssertTrue(Defaults[.showCatCompanion])
    XCTAssertNil(Defaults[.pixelCatDonationLastPromptAt])
  }

  @MainActor
  func test_debugResetPixelCatPurchaseReturnsToUnpurchasedState() {
    let previousHasAdoptedPixelCat = Defaults[.hasAdoptedPixelCat]
    let previousShowCatCompanion = Defaults[.showCatCompanion]
    let previousLastPromptAt = Defaults[.pixelCatDonationLastPromptAt]
    defer {
      Defaults[.hasAdoptedPixelCat] = previousHasAdoptedPixelCat
      Defaults[.showCatCompanion] = previousShowCatCompanion
      Defaults[.pixelCatDonationLastPromptAt] = previousLastPromptAt
    }

    Defaults[.hasAdoptedPixelCat] = true
    Defaults[.showCatCompanion] = true
    Defaults[.pixelCatDonationLastPromptAt] = Date()

    PixelCatDonationStore.shared.resetAdoptionStateForDebug(clearStoreKitTransactions: false)

    XCTAssertFalse(Defaults[.hasAdoptedPixelCat])
    XCTAssertFalse(Defaults[.showCatCompanion])
    XCTAssertNil(Defaults[.pixelCatDonationLastPromptAt])
    XCTAssertFalse(PixelCatDonationStore.shared.isAdopted)
    XCTAssertNil(PixelCatDonationStore.shared.errorMessage)
  }

  func test_purchaseSuccessCopyUsesPlainPurchaseLanguage() {
    let previousLanguage = L10n.shared.language
    defer { L10n.shared.language = previousLanguage }

    L10n.shared.language = "zh"
    let chineseSuccessTitle = L10n.shared["prefs.pixel_cat_adoption_adopted_title"]
    let chineseSuccessMessage = L10n.shared["prefs.pixel_cat_adoption_adopted_desc"]

    XCTAssertEqual(chineseSuccessTitle, "购买成功")
    XCTAssertFalse(chineseSuccessTitle.contains("Pixel Cat Companion"))
    XCTAssertFalse(chineseSuccessTitle.contains("领养"))
    XCTAssertFalse(chineseSuccessMessage.contains("Pixel Cat Companion"))
    XCTAssertFalse(chineseSuccessMessage.contains("领养"))
    XCTAssertTrue(chineseSuccessMessage.hasPrefix("感谢你的支持。"))
    XCTAssertTrue(chineseSuccessMessage.contains("偏好设置"))
    XCTAssertTrue(chineseSuccessMessage.contains("隐藏"))
    XCTAssertTrue(chineseSuccessMessage.contains("颜色"))

    L10n.shared.language = "en"
    let englishSuccessTitle = L10n.shared["prefs.pixel_cat_adoption_adopted_title"]
    let englishSuccessMessage = L10n.shared["prefs.pixel_cat_adoption_adopted_desc"]

    XCTAssertEqual(englishSuccessTitle, "Purchase Complete")
    XCTAssertFalse(englishSuccessTitle.localizedCaseInsensitiveContains("Pixel Cat Companion"))
    XCTAssertFalse(englishSuccessMessage.localizedCaseInsensitiveContains("Pixel Cat Companion"))
    XCTAssertFalse(englishSuccessMessage.localizedCaseInsensitiveContains("adopt"))
    XCTAssertTrue(englishSuccessMessage.hasPrefix("Thank you for your support."))
    XCTAssertTrue(englishSuccessMessage.localizedCaseInsensitiveContains("preferences"))
    XCTAssertTrue(englishSuccessMessage.localizedCaseInsensitiveContains("hide"))
    XCTAssertTrue(englishSuccessMessage.localizedCaseInsensitiveContains("color"))
  }

  private func loadDebugStoreKitConfiguration() throws -> [String: Any] {
    let data = try Data(contentsOf: debugStoreKitConfigurationURL())

    return try XCTUnwrap(
      JSONSerialization.jsonObject(with: data) as? [String: Any])
  }

  private func debugStoreKitConfigurationURL() -> URL {
    let testFileURL = URL(fileURLWithPath: #filePath)
    let repositoryRootURL = testFileURL
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    return repositoryRootURL
      .appendingPathComponent("Kumu/Resources/StoreKit/KumuDebug.storekit")
  }
}

@MainActor
private final class ProductLoadGate {
  private let startedExpectation: XCTestExpectation
  private var continuation: CheckedContinuation<[Product], Never>?

  init(startedExpectation: XCTestExpectation) {
    self.startedExpectation = startedExpectation
  }

  func load() async -> [Product] {
    startedExpectation.fulfill()
    return await withCheckedContinuation { continuation in
      self.continuation = continuation
    }
  }

  func resume(with products: [Product]) {
    continuation?.resume(returning: products)
    continuation = nil
  }
}
