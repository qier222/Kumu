import AppKit
import Logging
import SwiftData
import SwiftUI

@Observable
class AppState {
  private let logger = Logger(label: "com.getclipo.app-state")
  var clipboardMonitor: ClipboardMonitor?
  var pasteService = PasteService()
  var appFilterService: AppFilterService?
  var mainWindowManager = MainWindowManager()
  var mainWindowClickOutsideMonitor = MainWindowClickOutsideMonitor()

  func setupClipboardMonitor(modelContainer: ModelContainer) {
    logger.info("🔧 开始设置剪贴板监控器...")

    let context = ModelContext(modelContainer)

    clipboardMonitor = ClipboardMonitor(modelContext: context)
    logger.info("📦 ClipboardMonitor 实例已创建")

    // 设置过滤服务
    appFilterService = clipboardMonitor?.getAppFilterService()
    logger.info("📦 AppFilterService 实例已创建")

    clipboardMonitor?.startMonitoring()
    logger.info("🚀 剪贴板监控器已在应用级别启动")
  }
}
