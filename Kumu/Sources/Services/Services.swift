import Logging
import SwiftData

final class Services {
  private let logger = Logger(label: Constants.loggerLabel("services"))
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
  let historyCleanupService: HistoryCleanupService
  let clipSpaceStorageService: ClipSpaceStorageService
  let usageStatsStorageService: UsageStatsStorageService
  let menuBarService: MenuBarService
  let dockIconVisibilityService: DockIconVisibilityService
  let colorSamplerService: ColorSamplerService
  let globalShortcutsService: GlobalShortcutsService
  let languageService: LanguageService
  let actionsPanelManager: ActionsPanelManager
  let catCompanionWindowManager: CatCompanionWindowManager
  let softwareUpdateService: SoftwareUpdateService

  init(modelContainer: ModelContainer, appState: AppState) {
    logger.info("🔧 初始化服务容器")
    self.modelContext = ModelContext(modelContainer)
    self.appState = appState

    self.ignoreAppsService = IgnoreAppsService()
    self.soundEffectService = SoundEffectService()
    self.clipRecordStorageService = ClipRecordStorageService(modelContainer: modelContainer)
    self.historyCleanupService = HistoryCleanupService(
      clipRecordStorageService: clipRecordStorageService)
    self.clipSpaceStorageService = ClipSpaceStorageService(modelContainer: modelContainer)
    self.usageStatsStorageService = UsageStatsStorageService(modelContainer: modelContainer)
    self.pasteboardMonitor = PasteboardMonitor()
    self.mainWindowManager = MainWindowManager(modelContext: modelContext, appState: appState)
    self.actionsPanelManager = ActionsPanelManager(modelContext: modelContext, appState: appState)
    self.catCompanionWindowManager = CatCompanionWindowManager()
    self.pasteService = PasteService()
    self.mainWindowClickOutsideMonitor = MainWindowClickOutsideMonitor()
    self.menuBarService = MenuBarService()
    self.dockIconVisibilityService = DockIconVisibilityService()
    self.colorSamplerService = ColorSamplerService(
      clipRecordStorageService: clipRecordStorageService,
      usageStatsStorageService: usageStatsStorageService,
      soundEffectService: soundEffectService
    )
    self.globalShortcutsService = GlobalShortcutsService()
    self.languageService = LanguageService()
    self.softwareUpdateService = SoftwareUpdateService()

    setupDependencies()
    historyCleanupService.start()
    logger.info("✅ 服务容器初始化完成")
  }

  private func setupDependencies() {
    pasteService.mainWindowManager = mainWindowManager
    pasteService.usageStatsStorageService = usageStatsStorageService
    pasteService.appState = appState
    pasteboardMonitor.ignoreAppsService = ignoreAppsService
    pasteboardMonitor.soundEffectService = soundEffectService
    pasteboardMonitor.clipRecordStorageService = clipRecordStorageService
    pasteboardMonitor.usageStatsStorageService = usageStatsStorageService
    mainWindowManager.usageStatsStorageService = usageStatsStorageService
    mainWindowManager.catCompanionWindowManager = catCompanionWindowManager
    mainWindowClickOutsideMonitor.mainWindowManager = mainWindowManager
  }
}
