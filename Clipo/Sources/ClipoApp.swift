import AppKit
import Logging
import Sparkle
import SwiftData
import SwiftUI

@main
struct ClipoApp: App {
  private let logger = Logger(label: "com.getclipo.app")
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
  @State var appState = AppState()
  private let updaterController: SPUStandardUpdaterController
  let modelContainer: ModelContainer

  init() {
    updaterController = SPUStandardUpdaterController(
      startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)

    self.modelContainer = createModelContainer()

    appDelegate.modelContainer = self.modelContainer

    Services.shared = Services(modelContainer: modelContainer, appState: appState)

    logger.info("✅ Clipo Application Support Directory: \(Constants.appSupportURL.path)")
  }

  var body: some Scene {
    #if DEBUG
      Window("调试", id: "debug") {
        DebugWindow()
          .environment(appState)
          .environment(\.modelContext, ModelContext(modelContainer))
      }

      Window("数据库", id: "database") {
        DatabaseWindow()
          .environment(appState)
          .environment(\.modelContext, ModelContext(modelContainer))
      }

      Window("UserDefaults", id: "userdefaults") {
        UserDefaultsWindow()
          .environment(appState)
          .environment(\.modelContext, ModelContext(modelContainer))
      }

      Window("Playground", id: "playground") {
        PlaygroundWindow()
          .environment(appState)
          .environment(\.modelContext, ModelContext(modelContainer))
      }
    #endif

    Window("偏好设置", id: "preferences") {
      PreferencesWindow()
        .environment(appState)
        .environment(\.modelContext, ModelContext(modelContainer))
    }
    .windowToolbarStyle(.unified)
    .windowResizability(.contentSize)
  }
}
