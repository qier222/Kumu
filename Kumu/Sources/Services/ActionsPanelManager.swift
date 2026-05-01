import SwiftData

final class ActionsPanelManager {
  private let appState: AppState

  init(modelContext: ModelContext, appState: AppState) {
    self.appState = appState
  }

  func show(for record: ClipRecord) {
    guard ClipRecordActionResolver.hasActions(for: record) else {
      return
    }

    appState.showActionsPopover(for: record)
  }

  func hide() {
    appState.hideActionsPopover()
  }
}
