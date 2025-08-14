import Logging
import SwiftData

final class Services {
  private let logger = Logger(label: "com.getclipo.services")
  static var shared: Services!
  let modelContext: ModelContext

  let clipboardMonitor: ClipboardMonitor
  let pasteService: PasteService
  let appFilterService: AppFilterService
  let mainWindowManager: MainWindowManager
  let mainWindowClickOutsideMonitor: MainWindowClickOutsideMonitor
  let soundEffectService: SoundEffectService
  let clipboardStorageService: ClipboardStorageService
  let menuBarService: MenuBarService
  let globalHotkeyService: GlobalHotkeyService

  init(modelContainer: ModelContainer) {
    logger.info("🔧 初始化服务容器")
    self.modelContext = ModelContext(modelContainer)

    // No dependencies
    self.appFilterService = AppFilterService()
    self.soundEffectService = SoundEffectService()
    self.clipboardStorageService = ClipboardStorageService(modelContext: modelContext)

    // Got dependencies
    self.clipboardMonitor = ClipboardMonitor(modelContext: modelContext)
    self.mainWindowManager = MainWindowManager(modelContext: modelContext)
    self.pasteService = PasteService(modelContext: modelContext)
    self.mainWindowClickOutsideMonitor = MainWindowClickOutsideMonitor()
    self.menuBarService = MenuBarService(modelContext: modelContext)
    self.globalHotkeyService = GlobalHotkeyService()

    setupDependencies()
    logger.info("✅ 服务容器初始化完成")
  }

  private func setupDependencies() {
    pasteService.mainWindowManager = mainWindowManager
    clipboardMonitor.appFilterService = appFilterService
    clipboardMonitor.soundEffectService = soundEffectService
    clipboardMonitor.clipboardStorageService = clipboardStorageService
    mainWindowClickOutsideMonitor.mainWindowManager = mainWindowManager
  }
}
