import AppKit
import Logging
import SwiftData
import SwiftUI

@main
struct ClipoApp: App {
  private let logger = Logger(label: "clipo.app")
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
  @State var appState = AppState()

  let modelContainer: ModelContainer

  init() {

    do {
      self.modelContainer = try ModelContainer(for: ClipRecord.self)
    } catch {
      fatalError("❌ 无法初始化 SwiftData: \(error)")
    }
    appDelegate.modelContainer = self.modelContainer  // 注入给 AppDelegate

    appDelegate.appState = appState
  }

  var body: some Scene {
    // WindowGroup("主窗口", id: "main") {
    //   // 没有主窗口
    // }

    // WindowGroup("调试", id: "debug") {
    //   DebugWindow()
    //     .environment(appState)
    //     .environment(\.modelContext, ModelContext(modelContainer))
    // }

    WindowGroup("偏好设置", id: "preferences") {
      PreferencesWindow()
        .environment(appState)
        .environment(\.modelContext, ModelContext(modelContainer))
    }
    .windowStyle(.hiddenTitleBar)
    .windowToolbarStyle(.unified)
    .windowResizability(.contentSize)
  }
}
