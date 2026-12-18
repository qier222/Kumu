import AppKit
import Combine
import SwiftUI

@MainActor
final class AccessibilityPermissionPromptPresenter: NSObject, NSWindowDelegate {
  private let windowControlInset: CGFloat = 16
  private let pollingInterval: TimeInterval = 0.5
  private let grantedAutoCloseDelay: TimeInterval = 1.1

  private var didChooseAction = false
  private var isRunningModal = false
  private var selectedChoice: AccessibilityPermissionService.PastePermissionChoice = .dismissed
  private var window: AccessibilityPermissionAlertWindow?
  private var hostingView: NSHostingView<AnyView>?
  private var windowControlConstraints: [NSLayoutConstraint] = []
  private var model = AccessibilityPermissionPromptModel()
  private var permissionPollingTimer: Timer?
  private var autoCloseTimer: Timer?
  private var languageCancellable: AnyCancellable?
  private var onPreviewClose: (() -> Void)?

  deinit {
    permissionPollingTimer?.invalidate()
    autoCloseTimer?.invalidate()
  }

  func runModal(
    checkPermission: @escaping () -> Bool,
    requestSystemPrompt: @escaping () -> Bool,
    openSystemSettings: @escaping () -> Void
  ) -> AccessibilityPermissionService.PastePermissionChoice {
    model = AccessibilityPermissionPromptModel(isPreviewMode: false)
    didChooseAction = false
    selectedChoice = .dismissed

    let window = makeWindow(
      checkPermission: checkPermission,
      requestSystemPrompt: requestSystemPrompt,
      openSystemSettings: openSystemSettings
    )
    self.window = window
    startPermissionPolling(checkPermission: checkPermission)

    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    configureWindowControls(for: window)

    isRunningModal = true
    NSApp.runModal(for: window)
    isRunningModal = false

    stopTimers()

    if window.isVisible {
      window.close()
    }

    return selectedChoice
  }

  func presentPreview(
    initialGranted: Bool = false,
    openSystemSettings: @escaping () -> Void,
    onClose: (() -> Void)? = nil
  ) {
    if let existingWindow = window {
      model.isPermissionGranted = initialGranted
      model.isWaitingForPermission = false
      updateWindowSize(animated: true)
      NSApp.activate(ignoringOtherApps: true)
      existingWindow.makeKeyAndOrderFront(nil)
      return
    }

    model = AccessibilityPermissionPromptModel(isPreviewMode: true)
    model.isPermissionGranted = initialGranted
    onPreviewClose = onClose

    let window = makeWindow(
      checkPermission: { false },
      requestSystemPrompt: { false },
      openSystemSettings: openSystemSettings
    )
    self.window = window

    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    configureWindowControls(for: window)
  }

  private func makeWindow(
    checkPermission: @escaping () -> Bool,
    requestSystemPrompt: @escaping () -> Bool,
    openSystemSettings: @escaping () -> Void
  ) -> AccessibilityPermissionAlertWindow {
    let promptView = AccessibilityPermissionPromptView(
      model: model,
      onOpenSystemSettings: { [weak self] in
        self?.handleOpenSystemSettings(
          checkPermission: checkPermission,
          requestSystemPrompt: requestSystemPrompt,
          openSystemSettings: openSystemSettings
        )
      },
      onCopyToPasteboard: { [weak self] in
        self?.finish(with: .copyToPasteboard)
      },
      onDone: { [weak self] in
        self?.finish(with: .directPaste)
      }
    )
    let hostingView = NSHostingView(
      rootView: AnyView(promptView.ignoresSafeArea(.container, edges: .top))
    )
    self.hostingView = hostingView

    let contentSize = fittingContentSize(for: hostingView)
    let window = AccessibilityPermissionAlertWindow(
      contentRect: NSRect(origin: .zero, size: contentSize),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    window.title = L10n.shared["accessibility.permission.title"]
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.identifier = NSUserInterfaceItemIdentifier("accessibility-permission-choice")
    window.isReleasedWhenClosed = false
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = true
    window.isMovableByWindowBackground = false
    window.contentMinSize = contentSize
    window.contentMaxSize = contentSize
    window.collectionBehavior = [.fullScreenNone]
    window.delegate = self
    window.onCancel = { [weak self] in
      self?.dismiss()
    }
    window.contentView = hostingView
    configureWindowControls(for: window)
    window.center()

    languageCancellable = L10n.shared.$language
      .dropFirst()
      .receive(on: RunLoop.main)
      .sink { [weak self] _ in
        Task { @MainActor in
          self?.window?.title = L10n.shared["accessibility.permission.title"]
          self?.updateWindowSize(animated: true)
        }
      }

    return window
  }

  private func handleOpenSystemSettings(
    checkPermission: @escaping () -> Bool,
    requestSystemPrompt: @escaping () -> Bool,
    openSystemSettings: @escaping () -> Void
  ) {
    if !model.isPreviewMode && !model.hasRequestedSystemPrompt {
      model.hasRequestedSystemPrompt = true
      if requestSystemPrompt() {
        handlePermissionGranted()
        return
      }
    }

    openSystemSettings()

    if !model.isPreviewMode && checkPermission() {
      handlePermissionGranted()
      return
    }

    if !model.isWaitingForPermission {
      model.isWaitingForPermission = true
      updateWindowSize(animated: true)
    }
  }

  private func startPermissionPolling(checkPermission: @escaping () -> Bool) {
    stopTimers()

    let timer = Timer(timeInterval: pollingInterval, repeats: true) { [weak self] _ in
      Task { @MainActor [weak self] in
        guard let self, !self.model.isPermissionGranted else { return }
        if checkPermission() {
          self.handlePermissionGranted()
        }
      }
    }
    RunLoop.main.add(timer, forMode: .common)
    permissionPollingTimer = timer
  }

  private func handlePermissionGranted() {
    permissionPollingTimer?.invalidate()
    permissionPollingTimer = nil

    model.isWaitingForPermission = false
    model.isPermissionGranted = true
    updateWindowSize(animated: true)

    autoCloseTimer?.invalidate()
    let timer = Timer(timeInterval: grantedAutoCloseDelay, repeats: false) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.finish(with: .directPaste)
      }
    }
    RunLoop.main.add(timer, forMode: .common)
    autoCloseTimer = timer
  }

  private func stopTimers() {
    permissionPollingTimer?.invalidate()
    permissionPollingTimer = nil
    autoCloseTimer?.invalidate()
    autoCloseTimer = nil
  }

  private func finish(with choice: AccessibilityPermissionService.PastePermissionChoice) {
    stopTimers()
    selectedChoice = choice
    didChooseAction = true

    if isRunningModal {
      NSApp.stopModal()
    }

    window?.close()
  }

  private func dismiss() {
    stopTimers()
    selectedChoice = .dismissed

    if isRunningModal {
      NSApp.stopModal()
    }

    window?.close()
  }

  private func updateWindowSize(animated: Bool) {
    guard let window, let hostingView else { return }
    let newSize = fittingContentSize(for: hostingView)
    window.contentMinSize = newSize
    window.contentMaxSize = newSize

    var frame = window.frame
    let currentContentRect = window.contentRect(forFrameRect: frame)
    let heightDelta = newSize.height - currentContentRect.height
    guard abs(heightDelta) > 0.5 || abs(newSize.width - currentContentRect.width) > 0.5 else {
      return
    }

    frame.origin.y -= heightDelta
    frame.size.height += heightDelta
    frame.size.width = newSize.width
    window.setFrame(frame, display: true, animate: animated)
    configureWindowControls(for: window)
  }

  private func fittingContentSize<Content: View>(for hostingView: NSHostingView<Content>) -> NSSize {
    hostingView.setFrameSize(
      NSSize(width: AccessibilityPermissionPromptView.preferredWidth, height: 1)
    )
    hostingView.layoutSubtreeIfNeeded()

    return NSSize(
      width: AccessibilityPermissionPromptView.preferredWidth,
      height: ceil(hostingView.fittingSize.height)
    )
  }

  private func configureWindowControls(for window: NSWindow) {
    guard
      let closeButton = window.standardWindowButton(.closeButton),
      let miniaturizeButton = window.standardWindowButton(.miniaturizeButton),
      let zoomButton = window.standardWindowButton(.zoomButton),
      let buttonContainer = closeButton.superview
    else { return }

    closeButton.isEnabled = true
    miniaturizeButton.isEnabled = false
    zoomButton.isEnabled = false

    NSLayoutConstraint.deactivate(windowControlConstraints)
    windowControlConstraints = []

    let controlSpacing = max(6, miniaturizeButton.frame.minX - closeButton.frame.maxX)

    for button in [closeButton, miniaturizeButton, zoomButton] {
      button.translatesAutoresizingMaskIntoConstraints = false
    }

    windowControlConstraints = [
      closeButton.leadingAnchor.constraint(
        equalTo: buttonContainer.leadingAnchor,
        constant: windowControlInset
      ),
      closeButton.topAnchor.constraint(
        equalTo: buttonContainer.topAnchor,
        constant: windowControlInset
      ),
      miniaturizeButton.leadingAnchor.constraint(
        equalTo: closeButton.trailingAnchor,
        constant: controlSpacing
      ),
      miniaturizeButton.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
      zoomButton.leadingAnchor.constraint(
        equalTo: miniaturizeButton.trailingAnchor,
        constant: controlSpacing
      ),
      zoomButton.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
    ]
    NSLayoutConstraint.activate(windowControlConstraints)
  }

  func windowShouldZoom(_ window: NSWindow, toFrame newFrame: NSRect) -> Bool {
    false
  }

  func windowWillClose(_ notification: Notification) {
    guard notification.object as? NSWindow === window else { return }

    stopTimers()
    languageCancellable?.cancel()
    languageCancellable = nil

    if !didChooseAction {
      selectedChoice = .dismissed
    }

    if isRunningModal {
      NSApp.stopModal()
    }

    NSLayoutConstraint.deactivate(windowControlConstraints)
    windowControlConstraints = []
    hostingView = nil
    window = nil

    let closeHandler = onPreviewClose
    onPreviewClose = nil
    closeHandler?()
  }
}

private final class AccessibilityPermissionAlertWindow: NSWindow {
  var onCancel: (() -> Void)?

  override func miniaturize(_ sender: Any?) {}

  override func zoom(_ sender: Any?) {}

  override func toggleFullScreen(_ sender: Any?) {}

  override func cancelOperation(_ sender: Any?) {
    onCancel?()
  }
}
