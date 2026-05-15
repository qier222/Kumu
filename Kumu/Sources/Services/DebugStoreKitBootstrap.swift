#if DEBUG
import Darwin
import Foundation
import Logging
import ObjectiveC.runtime

enum DebugStoreKitBootstrap {
  private static let logger = Logger(label: Constants.loggerLabel("storekit.debug"))
  private static var xctestHandle: UnsafeMutableRawPointer?
  private static var storeKitTestHandle: UnsafeMutableRawPointer?
  private static var session: AnyObject?

  static func activateIfNeeded() {
    guard Constants.bundleIdentifier == Constants.debugBundleIdentifier else { return }
    guard session == nil else { return }

    guard let configURL = Bundle.main.url(forResource: "KumuDebug", withExtension: "storekit") else {
      logger.warning("未找到 Debug 本地 StoreKit 配置资源")
      return
    }

    guard loadDeveloperFramework(named: "XCTest", handle: &xctestHandle),
      loadDeveloperFramework(named: "StoreKitTest", handle: &storeKitTestHandle)
    else {
      return
    }

    guard let sessionClass = NSClassFromString("SKTestSession") else {
      logger.warning("未找到 StoreKitTest.SKTestSession")
      return
    }

    guard let instance = class_createInstance(sessionClass, 0) as AnyObject? else {
      logger.warning("创建 StoreKitTest.SKTestSession 失败")
      return
    }

    let initializer = NSSelectorFromString("initWithContentsOfURL:error:")
    guard instance.responds(to: initializer),
      let initializedSession = instance.perform(initializer, with: configURL, with: nil)?
        .takeRetainedValue()
    else {
      logger.warning("启用 Debug 本地 StoreKit 配置失败")
      return
    }

    session = initializedSession
    logger.info("已启用 Debug 本地 StoreKit 配置: \(configURL.lastPathComponent)")
  }

  @discardableResult
  static func clearTransactionsIfPossible() -> Bool {
    activateIfNeeded()

    guard let session else {
      logger.warning("无法清除 Debug StoreKit 交易：测试会话未启用")
      return false
    }

    let clearTransactionsSelector = NSSelectorFromString("clearTransactions")
    guard session.responds(to: clearTransactionsSelector) else {
      logger.warning("无法清除 Debug StoreKit 交易：SKTestSession 不支持 clearTransactions")
      return false
    }

    _ = session.perform(clearTransactionsSelector)
    logger.info("已清除 Debug StoreKit 测试交易")
    return true
  }

  private static func loadDeveloperFramework(
    named frameworkName: String,
    handle: inout UnsafeMutableRawPointer?
  ) -> Bool {
    if handle != nil {
      return true
    }

    let frameworkPath =
      "/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/Library/Frameworks/\(frameworkName).framework/Versions/A/\(frameworkName)"

    guard FileManager.default.fileExists(atPath: frameworkPath) else {
      logger.warning("未找到 Xcode Developer Framework: \(frameworkPath)")
      return false
    }

    guard let loadedHandle = dlopen(frameworkPath, RTLD_NOW | RTLD_GLOBAL) else {
      let errorMessage = dlerror().map { String(cString: $0) } ?? "unknown error"
      logger.warning("加载 \(frameworkName).framework 失败: \(errorMessage)")
      return false
    }

    handle = loadedHandle
    return true
  }
}
#endif
