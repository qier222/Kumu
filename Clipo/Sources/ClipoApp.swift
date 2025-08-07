import AppKit
import Logging
import SwiftData
import SwiftUI

@main
struct ClipoApp: App {
  private let logger = Logger(label: "clipo.app")
  @StateObject private var appState = AppState()

  init() {
    logger.info("🚀 Clipo 应用已启动")
  }

  var body: some Scene {
    WindowGroup {
      ContentView()
        .background(.clear)
        .environmentObject(appState)
    }
    .defaultSize(width: 254, height: 800)
    .windowStyle(.plain)
    .modelContainer(for: ClipRecord.self) { result in
      switch result {
      case .success(let container):
        Task { @MainActor in
          appState.setupClipboardMonitor(with: container)
        }
      case .failure(let error):
        logger.error("❌ 创建模型容器失败: \(error)")
      }
    }
  }
}

// 应用状态管理类
@MainActor
class AppState: ObservableObject {
  private let logger = Logger(label: "clipo.app.state")
  private var clipboardMonitor: ClipboardMonitor?
  private var modelContainer: ModelContainer?
  @Published var pasteService = PasteService()

  func setupClipboardMonitor(with container: ModelContainer) {
    logger.info("🔧 开始设置剪贴板监控器...")

    self.modelContainer = container
    let context = ModelContext(container)

    clipboardMonitor = ClipboardMonitor(modelContext: context)
    logger.info("📦 ClipboardMonitor 实例已创建")

    clipboardMonitor?.startMonitoring()
    logger.info("🚀 剪贴板监控器已在应用级别启动")
  }

  func stopClipboardMonitor() {
    clipboardMonitor?.stopMonitoring()
    clipboardMonitor = nil
    logger.info("✅ 剪贴板监控器已停止")
  }
}
