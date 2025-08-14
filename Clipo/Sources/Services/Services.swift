import SwiftData

@Observable
final class Services {
  static var shared: Services!
  let modelContext: ModelContext

  let clipboardMonitor: ClipboardMonitor
  let pasteService: PasteService
  let appFilterService: AppFilterService
  let mainWindowManager: MainWindowManager
  let clickOutsideMonitor: MainWindowClickOutsideMonitor
  let soundEffectService: SoundEffectService
  let clipboardStorageService: ClipboardStorageService
  let menuBarService: MenuBarService
  let globalHotkeyService: GlobalHotkeyService

  init(modelContainer: ModelContainer) {
    self.modelContext = ModelContext(modelContainer)

    self.clipboardMonitor = ClipboardMonitor(modelContext: modelContext)
    self.pasteService = PasteService(modelContext: modelContext)
    self.appFilterService = AppFilterService()
    self.mainWindowManager = MainWindowManager(modelContext: modelContext)
    self.clickOutsideMonitor = MainWindowClickOutsideMonitor()
    self.soundEffectService = SoundEffectService()
    self.clipboardStorageService = ClipboardStorageService(modelContext: modelContext)
    self.menuBarService = MenuBarService(modelContext: modelContext)
    self.globalHotkeyService = GlobalHotkeyService()

    setupDependencies()
  }

  private func setupDependencies() {
    pasteService.mainWindowManager = mainWindowManager
    clipboardMonitor.appFilterService = appFilterService
    clipboardMonitor.soundEffectService = soundEffectService
    clipboardMonitor.clipboardStorageService = clipboardStorageService
  }
}
