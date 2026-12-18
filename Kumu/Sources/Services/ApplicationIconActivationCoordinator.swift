struct ApplicationIconActivationCoordinator {
  let createMainWindowIfNeeded: () -> Void
  let showMainWindow: () -> Void

  func presentMainWindowAfterLaunch(wasLaunchedAtLogin: Bool) {
    createMainWindowIfNeeded()
    guard !wasLaunchedAtLogin else { return }

    showMainWindow()
  }

  @discardableResult
  func presentMainWindowAfterReopen(hasVisibleWindows _: Bool) -> Bool {
    createMainWindowIfNeeded()
    showMainWindow()
    return false
  }
}
