import Logging
import SwiftData

final class Services {
  private let logger = Logger(label: "com.getclipo.services")
  static var shared: Services!
  let modelContext: ModelContext
  let appState: AppState

  let pasteboardMonitor: PasteboardMonitor
  let pasteService: PasteService
  let ignoreAppsService: IgnoreAppsService
  let mainWindowManager: MainWindowManager
  let mainWindowClickOutsideMonitor: MainWindowClickOutsideMonitor
  let soundEffectService: SoundEffectService
  let clipRecordStorageService: ClipRecordStorageService
  let clipSpaceStorageService: ClipSpaceStorageService
  let menuBarService: MenuBarService
  let globalShortcutsService: GlobalShortcutsService
  let languageService: LanguageService

  init(modelContainer: ModelContainer, appState: AppState) {
    logger.info("🔧 初始化服务容器")
    self.modelContext = ModelContext(modelContainer)
    self.appState = appState

    self.ignoreAppsService = IgnoreAppsService()
    self.soundEffectService = SoundEffectService()
    self.clipRecordStorageService = ClipRecordStorageService(modelContext: modelContext)
    self.clipSpaceStorageService = ClipSpaceStorageService(modelContext: modelContext)
    self.pasteboardMonitor = PasteboardMonitor(modelContext: modelContext)
    self.mainWindowManager = MainWindowManager(modelContext: modelContext, appState: appState)
    self.pasteService = PasteService(modelContext: modelContext)
    self.mainWindowClickOutsideMonitor = MainWindowClickOutsideMonitor()
    self.menuBarService = MenuBarService()
    self.globalShortcutsService = GlobalShortcutsService()
    self.languageService = LanguageService()

    setupDependencies()
    logger.info("✅ 服务容器初始化完成")
  }

  private func setupDependencies() {
    pasteService.mainWindowManager = mainWindowManager
    pasteboardMonitor.ignoreAppsService = ignoreAppsService
    pasteboardMonitor.soundEffectService = soundEffectService
    pasteboardMonitor.clipRecordStorageService = clipRecordStorageService
    mainWindowClickOutsideMonitor.mainWindowManager = mainWindowManager
  }
}
