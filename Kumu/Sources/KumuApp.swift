import AppKit
import Logging
import SwiftData
import SwiftUI

@main
struct KumuApp: App {
  private let logger = Logger(label: Constants.loggerLabel("app"))
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
  @ObservedObject private var l10n = L10n.shared
  @State var appState = AppState()
  let modelContainer: ModelContainer

  init() {
    let containerResult = createModelContainerWithStatus()
    self.modelContainer = containerResult.container

    let initialAppState = AppState()
    initialAppState.isUsingInMemoryFallbackStore = containerResult.isUsingInMemoryFallback
    _appState = State(initialValue: initialAppState)

    appDelegate.modelContainer = self.modelContainer

    Services.shared = Services(modelContainer: modelContainer, appState: initialAppState)

    logger.info(
      "✅ \(Constants.appName) Application Support Directory: \(Constants.appSupportURL.path)")
  }

  var body: some Scene {
    #if DEBUG
      Window("调试", id: "debug") {
        DebugWindow(modelContainer: modelContainer)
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

      Window("猫咪动作调试", id: "cat-sprite-debug") {
        CatSpriteDebugWindow()
      }
      .defaultSize(width: 920, height: 720)
    #endif

    Window(l10n["general.preferences"], id: "preferences") {
      PreferencesWindow()
        .environment(appState)
        .environment(\.modelContext, ModelContext(modelContainer))
    }
    .windowToolbarStyle(.unified)
    .windowResizability(.contentSize)
    .defaultLaunchBehavior(.suppressed)
    .restorationBehavior(.disabled)

    Window(l10n["usage_stats.title"], id: "statistics") {
      UsageWindow()
        .frame(minWidth: 800, idealWidth: 1024, maxWidth: 1200)
        .environment(appState)
        .environment(\.modelContext, ModelContext(modelContainer))
    }
    .windowToolbarStyle(.unified(showsTitle: false))
    .defaultSize(width: 1024, height: 760)
    .windowResizability(.contentSize)
    .defaultLaunchBehavior(.suppressed)
    .restorationBehavior(.disabled)
  }
}
