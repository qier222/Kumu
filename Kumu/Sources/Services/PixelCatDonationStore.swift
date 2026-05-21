import Defaults
import Foundation
import Logging
import Observation
import StoreKit

enum PixelCatDonationProduct {
  static let productID = "kumu_pixel_cat_companion"
  static let displayName = "Pixel Cat Companion"
  static let fallbackPriceDescription = "$4.99 / ¥28"
}

enum PixelCatDonationPromptSchedule {
  static let firstPromptDelay: TimeInterval = 7 * 24 * 60 * 60
  static let repeatPromptDelay: TimeInterval = 30 * 24 * 60 * 60

  static func shouldPresent(
    now: Date,
    installedAt: Date?,
    lastPromptAt: Date?,
    hasAdopted: Bool
  ) -> Bool {
    guard !hasAdopted, let installedAt else { return false }
    guard now.timeIntervalSince(installedAt) >= firstPromptDelay else { return false }

    guard let lastPromptAt else { return true }
    return now.timeIntervalSince(lastPromptAt) >= repeatPromptDelay
  }
}

enum PixelCatDonationStoreError: LocalizedError {
  case productUnavailable
  case unverifiedTransaction

  var errorDescription: String? {
    switch self {
    case .productUnavailable:
      return "Pixel Cat Companion is unavailable"
    case .unverifiedTransaction:
      return "The transaction could not be verified"
    }
  }
}

@MainActor
@Observable
final class PixelCatDonationStore {
  typealias ProductLoader = ([String]) async throws -> [Product]

  static let shared = PixelCatDonationStore()

  private let logger = Logger(label: Constants.loggerLabel("pixel-cat-donation.store"))

  @ObservationIgnored private var transactionUpdatesTask: Task<Void, Never>?
  @ObservationIgnored private var productLoadTask: Task<[Product], Error>?
  @ObservationIgnored private let productLoader: ProductLoader
  private(set) var product: Product?
  private(set) var isLoadingProduct = false
  private(set) var isPurchasing = false
  private(set) var isRestoring = false
  private(set) var isAdopted = Defaults[.hasAdoptedPixelCat]
  private(set) var errorMessage: String?

  var displayPrice: String {
    product?.displayPrice ?? PixelCatDonationProduct.fallbackPriceDescription
  }

  init(
    productLoader: @escaping ProductLoader = { try await Product.products(for: $0) },
    observesTransactions: Bool = true
  ) {
    self.productLoader = productLoader

    if observesTransactions {
      transactionUpdatesTask = Task { [weak self] in
        await self?.observeTransactionUpdates()
      }
    }
  }

  deinit {
    transactionUpdatesTask?.cancel()
  }

  func loadProductIfNeeded() async {
    await loadProductIfNeeded(reportsErrors: false)
  }

  private func loadProductIfNeeded(reportsErrors: Bool) async {
    guard product == nil else { return }

    let loadTask: Task<[Product], Error>
    let startedNewLoad: Bool

    if let productLoadTask {
      loadTask = productLoadTask
      startedNewLoad = false
    } else {
      isLoadingProduct = true
      errorMessage = nil

      let productLoader = productLoader
      loadTask = Task {
        try await productLoader([PixelCatDonationProduct.productID])
      }
      productLoadTask = loadTask
      startedNewLoad = true
    }

    defer {
      if startedNewLoad {
        productLoadTask = nil
        isLoadingProduct = false
      }
    }

    do {
      let products = try await loadTask.value

      if product == nil {
        product = products.first
      }

      if product == nil {
        if reportsErrors {
          errorMessage = PixelCatDonationStoreError.productUnavailable.localizedDescription
        }
        if startedNewLoad {
          logger.error("未找到内购产品: \(PixelCatDonationProduct.productID)")
        }
      }
    } catch {
      if reportsErrors {
        errorMessage = error.localizedDescription
      }
      if startedNewLoad {
        logger.error("加载内购产品失败: \(error.localizedDescription)")
      }
    }
  }

  func refreshCurrentEntitlements() async {
    for await result in Transaction.currentEntitlements {
      guard let transaction = try? verifiedTransaction(from: result) else {
        continue
      }

      guard transaction.productID == PixelCatDonationProduct.productID else {
        continue
      }

      markAdopted()
      return
    }
  }

  func purchase() async -> Bool {
    guard !isPurchasing else { return false }

    isPurchasing = true
    errorMessage = nil
    defer { isPurchasing = false }

    if product == nil {
      await loadProductIfNeeded(reportsErrors: true)
    }

    guard let product else {
      errorMessage = PixelCatDonationStoreError.productUnavailable.localizedDescription
      return false
    }

    do {
      let result = try await product.purchase()

      switch result {
      case .success(let verificationResult):
        let transaction = try verifiedTransaction(from: verificationResult)
        markAdopted()
        await transaction.finish()
        logger.info("已完成 Pixel Cat Companion 内购")
        return true
      case .pending:
        errorMessage = nil
        logger.info("Pixel Cat Companion 内购等待 App Store 处理")
        return false
      case .userCancelled:
        logger.info("用户取消 Pixel Cat Companion 内购")
        return false
      @unknown default:
        logger.warning("Pixel Cat Companion 内购返回未知状态")
        return false
      }
    } catch {
      errorMessage = error.localizedDescription
      logger.error("Pixel Cat Companion 内购失败: \(error.localizedDescription)")
      return false
    }
  }

  func restorePurchases() async -> Bool {
    isRestoring = true
    errorMessage = nil
    defer { isRestoring = false }

    do {
      try await AppStore.sync()
      await refreshCurrentEntitlements()
      logger.info("已请求恢复 Pixel Cat Companion 购买")
      return isAdopted
    } catch {
      errorMessage = error.localizedDescription
      logger.error("恢复 Pixel Cat Companion 购买失败: \(error.localizedDescription)")
      return false
    }
  }

  #if DEBUG
    func resetAdoptionStateForDebug(clearStoreKitTransactions: Bool = true) {
      Defaults[.hasAdoptedPixelCat] = false
      Defaults[.showCatCompanion] = false
      Defaults[.pixelCatDonationLastPromptAt] = nil
      isAdopted = false
      errorMessage = nil

      if clearStoreKitTransactions {
        DebugStoreKitBootstrap.clearTransactionsIfPossible()
      }

      logger.info("已重置 Pixel Cat Companion 为未购买状态")
    }
  #endif

  private func observeTransactionUpdates() async {
    for await result in Transaction.updates {
      guard let transaction = try? verifiedTransaction(from: result) else {
        errorMessage = PixelCatDonationStoreError.unverifiedTransaction.localizedDescription
        logger.error("Pixel Cat Companion 交易校验失败")
        continue
      }

      guard transaction.productID == PixelCatDonationProduct.productID else {
        continue
      }

      markAdopted()
      await transaction.finish()
    }
  }

  private func verifiedTransaction(
    from result: VerificationResult<Transaction>
  ) throws -> Transaction {
    switch result {
    case .verified(let transaction):
      return transaction
    case .unverified:
      throw PixelCatDonationStoreError.unverifiedTransaction
    }
  }

  private func markAdopted() {
    Defaults[.hasAdoptedPixelCat] = true
    Defaults[.showCatCompanion] = true
    Defaults[.pixelCatDonationLastPromptAt] = nil
    isAdopted = true
    errorMessage = nil
  }
}
