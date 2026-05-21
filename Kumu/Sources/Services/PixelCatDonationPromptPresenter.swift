import AppKit
import Defaults
import Logging
import SwiftUI

@MainActor
final class PixelCatDonationPromptPresenter: NSObject, NSWindowDelegate {
  static let shared = PixelCatDonationPromptPresenter()

  private let windowControlInset: CGFloat = 16
  private let logger = Logger(label: Constants.loggerLabel("pixel-cat-donation.prompt"))
  private var windowControlConstraints: [NSLayoutConstraint] = []
  private var window: NSWindow?

  private override init() {}

  func scheduleAutomaticPromptIfNeeded() {
    registerInstallationDateIfNeeded()

    Task { @MainActor in
      await PixelCatDonationStore.shared.refreshCurrentEntitlements()
      try? await Task.sleep(for: .seconds(1.4))
      showAutomaticPromptIfNeeded(now: .now)
    }
  }

  func showFromSettings() {
    showPrompt()
  }

  private func registerInstallationDateIfNeeded() {
    guard Defaults[.pixelCatDonationInstalledAt] == nil else { return }
    Defaults[.pixelCatDonationInstalledAt] = .now
  }

  private func showAutomaticPromptIfNeeded(now: Date) {
    let shouldPresent = PixelCatDonationPromptSchedule.shouldPresent(
      now: now,
      installedAt: Defaults[.pixelCatDonationInstalledAt],
      lastPromptAt: Defaults[.pixelCatDonationLastPromptAt],
      hasAdopted: Defaults[.hasAdoptedPixelCat]
    )

    guard shouldPresent else { return }
    Defaults[.pixelCatDonationLastPromptAt] = now
    showPrompt()
  }

  private func showPrompt() {
    if let window {
      NSApp.activate(ignoringOtherApps: true)
      window.makeKeyAndOrderFront(nil)
      configureWindowControls(for: window)
      return
    }

    let promptView = PixelCatDonationPromptView(
      store: PixelCatDonationStore.shared,
      onAdopted: { [weak self] in
        self?.dismiss()
        self?.showAdoptionSuccessAlert()
      }
    )
    let hostingView = NSHostingView(
      rootView: promptView.ignoresSafeArea(.container, edges: .top)
    )
    let contentSize = fittingContentSize(for: hostingView)

    let window = PixelCatDonationAlertWindow(
      contentRect: NSRect(origin: .zero, size: contentSize),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    window.title = L10n.shared["donation.pixel_cat.window_title"]
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.identifier = NSUserInterfaceItemIdentifier("pixel-cat-donation")
    window.isReleasedWhenClosed = false
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = true
    window.isMovableByWindowBackground = false
    window.contentMinSize = contentSize
    window.contentMaxSize = contentSize
    window.collectionBehavior = [.fullScreenNone]
    window.delegate = self
    window.contentView = hostingView
    configureWindowControls(for: window)
    window.center()

    self.window = window
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    configureWindowControls(for: window)
    logger.info("已显示 Pixel Cat Companion 捐赠弹窗")
  }

  private func dismiss() {
    window?.close()
  }

  private func showAdoptionSuccessAlert() {
    let l10n = L10n.shared
    let alert = NSAlert()
    alert.messageText = l10n["prefs.pixel_cat_adoption_adopted_title"]
    alert.informativeText = l10n["prefs.pixel_cat_adoption_adopted_desc"]
    alert.alertStyle = .informational
    alert.addButton(withTitle: l10n["donation.pixel_cat.success_button"])

    NSApp.activate(ignoringOtherApps: true)
    alert.runModal()
  }

  private func fittingContentSize<Content: View>(for hostingView: NSHostingView<Content>) -> NSSize {
    hostingView.setFrameSize(NSSize(width: PixelCatDonationPromptView.preferredWidth, height: 1))
    hostingView.layoutSubtreeIfNeeded()

    return NSSize(
      width: PixelCatDonationPromptView.preferredWidth,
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
    NSLayoutConstraint.deactivate(windowControlConstraints)
    windowControlConstraints = []
    window = nil
  }
}

private final class PixelCatDonationAlertWindow: NSWindow {
  override func miniaturize(_ sender: Any?) {}

  override func zoom(_ sender: Any?) {}

  override func toggleFullScreen(_ sender: Any?) {}
}
