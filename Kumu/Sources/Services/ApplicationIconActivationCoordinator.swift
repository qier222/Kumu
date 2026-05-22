struct ApplicationIconActivationCoordinator {
  let createMainWindowIfNeeded: () -> Void
  let showMainWindow: () -> Void

  func presentMainWindowAfterLaunch() {
    createMainWindowIfNeeded()
    showMainWindow()
  }

  @discardableResult
  func presentMainWindowAfterReopen(hasVisibleWindows _: Bool) -> Bool {
    createMainWindowIfNeeded()
    showMainWindow()
    return false
  }
}
