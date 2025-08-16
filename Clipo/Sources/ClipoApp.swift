import AppKit
import Logging
import SwiftData
import SwiftUI

@main
struct ClipoApp: App {
  private let logger = Logger(label: "com.getclipo.app")
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
  @State var appState = AppState()

  let modelContainer: ModelContainer

  init() {
    do {
      self.modelContainer = try ModelContainer(for: ClipRecord.self, ClipFolder.self)
    } catch {
      fatalError("❌ 无法初始化 SwiftData: \(error)")
    }
    appDelegate.modelContainer = self.modelContainer
    Services.shared = Services(modelContainer: modelContainer)

    logger.info("✅ Clipo @main init 执行完毕")
  }

  var body: some Scene {
    WindowGroup("调试", id: "debug") {
      DebugWindow()
        .environment(appState)
        .environment(\.modelContext, ModelContext(modelContainer))
    }

    WindowGroup("数据库", id: "database") {
      DatabaseWindow()
        .environment(appState)
        .environment(\.modelContext, ModelContext(modelContainer))
    }

    WindowGroup("偏好设置", id: "preferences") {
      PreferencesWindow()
        .environment(appState)
        .environment(\.modelContext, ModelContext(modelContainer))
    }
    .windowToolbarStyle(.unified)
    .windowResizability(.contentSize)
  }
}
