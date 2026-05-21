import AppKit
import SwiftUI

@MainActor
final class AccessibilityPermissionPromptPresenter: NSObject, NSWindowDelegate {
  private let windowControlInset: CGFloat = 16
  private var didChooseAction = false
  private var isRunningModal = false
  private var selectedChoice: AccessibilityPermissionService.PastePermissionChoice = .dismissed
  private var window: AccessibilityPermissionAlertWindow?
  private var windowControlConstraints: [NSLayoutConstraint] = []

  func runModal() -> AccessibilityPermissionService.PastePermissionChoice {
    let promptView = AccessibilityPermissionPromptView(
      onDirectPaste: { [weak self] in
        self?.finish(with: .directPaste)
      },
      onCopyToPasteboard: { [weak self] in
        self?.finish(with: .copyToPasteboard)
      }
    )
    let hostingView = NSHostingView(
      rootView: promptView.ignoresSafeArea(.container, edges: .top)
    )
    let contentSize = fittingContentSize(for: hostingView)
    let window = AccessibilityPermissionAlertWindow(
      contentRect: NSRect(origin: .zero, size: contentSize),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    window.title = String(
      format: L10n.shared["accessibility.permission.title"],
      Constants.appName
    )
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

    self.window = window
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    configureWindowControls(for: window)

    isRunningModal = true
    NSApp.runModal(for: window)
    isRunningModal = false

    if window.isVisible {
      window.close()
    }

    return selectedChoice
  }

  private func finish(with choice: AccessibilityPermissionService.PastePermissionChoice) {
    selectedChoice = choice
    didChooseAction = true

    if isRunningModal {
      NSApp.stopModal()
    }

    window?.close()
  }

  private func dismiss() {
    selectedChoice = .dismissed

    if isRunningModal {
      NSApp.stopModal()
    }

    window?.close()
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

    if !didChooseAction {
      selectedChoice = .dismissed
    }

    if isRunningModal {
      NSApp.stopModal()
    }

    NSLayoutConstraint.deactivate(windowControlConstraints)
    windowControlConstraints = []
    window = nil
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
