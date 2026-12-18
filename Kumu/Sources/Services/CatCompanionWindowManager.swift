import AppKit
import Defaults
import Logging
import SwiftUI

struct CatCompanionWindowPlacement {
  static let defaultSize = NSSize(
    width: CGFloat(CatSpriteCatalog.frameSize),
    height: CGFloat(CatSpriteCatalog.frameSize)
  )
  static let rightInset: CGFloat = 38
  static let verticalGap: CGFloat = 0

  static func frame(
    parentFrame: NSRect,
    visibleFrame: NSRect,
    companionSize: NSSize = defaultSize
  ) -> NSRect {
    let preferredX = parentFrame.maxX - rightInset - companionSize.width
    let preferredY = parentFrame.maxY + verticalGap
    let maxX = visibleFrame.maxX - companionSize.width
    let maxY = visibleFrame.maxY - companionSize.height

    return NSRect(
      x: clamped(preferredX, lowerBound: visibleFrame.minX, upperBound: maxX),
      y: clamped(preferredY, lowerBound: visibleFrame.minY, upperBound: maxY),
      width: companionSize.width,
      height: companionSize.height
    )
  }

  static func bottomOffscreenFrame(targetFrame: NSRect, screenFrame: NSRect) -> NSRect {
    NSRect(
      x: targetFrame.origin.x,
      y: screenFrame.minY - targetFrame.height - verticalGap,
      width: targetFrame.width,
      height: targetFrame.height
    )
  }

  private static func clamped(
    _ value: CGFloat,
    lowerBound: CGFloat,
    upperBound: CGFloat
  ) -> CGFloat {
    guard lowerBound <= upperBound else { return lowerBound }
    return min(max(value, lowerBound), upperBound)
  }
}

enum CatCompanionActionSelection {
  static func availableActionIDs(for variant: CatCompanionVariant) -> [CatSpriteAction.ID] {
    guard
      let sheetDefinition = CatSpriteCatalog.sheets.first(where: { $0.id == variant.spriteSheetID })
    else {
      return [CatSpriteCatalog.idleBlinkActionID]
    }

    let expressiveActionIDs = sheetDefinition.actions.map(\.id).filter {
      $0 != CatSpriteCatalog.idleActionID && $0 != CatSpriteCatalog.idleBlinkActionID
    }

    if expressiveActionIDs.isEmpty {
      return sheetDefinition.actions.map(\.id)
    }
    return expressiveActionIDs
  }

  static func randomActionID(
    for variant: CatCompanionVariant,
    excluding excludedActionID: CatSpriteAction.ID?
  ) -> CatSpriteAction.ID {
    let actionIDs = availableActionIDs(for: variant)
    let nonRepeatingActionIDs = actionIDs.filter { $0 != excludedActionID }
    let candidates = nonRepeatingActionIDs.isEmpty ? actionIDs : nonRepeatingActionIDs

    return candidates.randomElement() ?? CatSpriteCatalog.idleBlinkActionID
  }
}

final class CatCompanionWindowManager {
  private let logger = Logger(label: Constants.loggerLabel("cat-companion.window"))
  private var showCatCompanion = Defaults[.showCatCompanion]
  private var variant = Defaults[.catCompanionVariant]
  private var actionID = CatSpriteCatalog.idleBlinkActionID
  private var window: CatCompanionPanel?
  private weak var parentWindow: NSWindow?
  private var defaultsObservers: [Task<Void, Never>] = []
  private var animationID = 0
  private let showDuration: TimeInterval = 0.22
  private let hideDuration: TimeInterval = 0.2

  init() {
    setupDefaultsObservers()
  }

  func attach(to parentWindow: NSWindow) {
    self.parentWindow = parentWindow

    if let companionWindow = window, companionWindow.parent !== parentWindow {
      companionWindow.parent?.removeChildWindow(companionWindow)
    }

    guard showCatCompanion else {
      suspendAnimationContent()
      window?.orderOut(nil)
      return
    }

    let companionWindow = ensureWindow()
    if companionWindow.parent !== parentWindow {
      parentWindow.addChildWindow(companionWindow, ordered: .above)
    }
    updatePosition(relativeTo: parentWindow)
  }

  func show(
    attachedTo parentWindow: NSWindow,
    animated: Bool = true,
    selectsNewAction: Bool = true
  ) {
    if selectsNewAction {
      selectRandomAction()
    }

    attach(to: parentWindow)
    refreshVisibility(animated: animated, movesFromBottom: true)
  }

  func hide(animated: Bool = true) {
    hideWindow(animated: animated)
  }

  deinit {
    defaultsObservers.forEach { $0.cancel() }
  }

  private func setupDefaultsObservers() {
    defaultsObservers = [
      Task { @MainActor [weak self] in
        for await value in Defaults.updates(.showCatCompanion) {
          self?.showCatCompanion = value
          self?.refreshVisibility(animated: true, movesFromBottom: true)
        }
      },
      Task { @MainActor [weak self] in
        for await value in Defaults.updates(.catCompanionVariant) {
          self?.variant = value
          self?.updateContentIfActive()
          self?.refreshVisibility(animated: true, movesFromBottom: false)
        }
      },
    ]
  }

  private func ensureWindow() -> CatCompanionPanel {
    if let window {
      return window
    }

    let panel = CatCompanionPanel(
      contentRect: NSRect(origin: .zero, size: CatCompanionWindowPlacement.defaultSize),
      styleMask: [.borderless, .utilityWindow, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    CrossApplicationOverlayPanelPolicy.apply(to: panel)
    panel.collectionBehavior.insert(.ignoresCycle)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.ignoresMouseEvents = true
    panel.animationBehavior = .none
    panel.alphaValue = 0
    window = panel
    return panel
  }

  private func updateContentIfActive() {
    guard
      showCatCompanion,
      let companionWindow = window,
      companionWindow.isVisible
    else {
      return
    }
    installAnimationContent(in: companionWindow)
  }

  private func installAnimationContent(in companionWindow: CatCompanionPanel) {
    if let hostingView = companionWindow.contentView as? NSHostingView<CatCompanionView> {
      hostingView.rootView = CatCompanionView(variant: variant, actionID: actionID)
    } else {
      companionWindow.contentView = NSHostingView(
        rootView: CatCompanionView(variant: variant, actionID: actionID)
      )
    }
  }

  private func selectRandomAction() {
    let nextActionID = CatCompanionActionSelection.randomActionID(
      for: variant,
      excluding: actionID
    )
    guard nextActionID != actionID else { return }

    actionID = nextActionID
    updateContentIfActive()
  }

  private func refreshVisibility(animated: Bool, movesFromBottom: Bool) {
    guard let parentWindow else {
      suspendAnimationContent()
      window?.orderOut(nil)
      return
    }

    guard showCatCompanion, parentWindow.isVisible else {
      hideWindow(animated: animated)
      return
    }

    attach(to: parentWindow)
    guard let window else { return }
    showWindow(
      window,
      relativeTo: parentWindow,
      animated: animated,
      movesFromBottom: movesFromBottom
    )
  }

  private func showWindow(
    _ window: CatCompanionPanel,
    relativeTo parentWindow: NSWindow,
    animated: Bool,
    movesFromBottom: Bool
  ) {
    animationID += 1
    let currentAnimationID = animationID
    let targetFrame = targetFrame(relativeTo: parentWindow)
    installAnimationContent(in: window)
    MainWindowPerformanceSignposts.signposter.emitEvent("Cat Animation Started")

    guard animated else {
      window.setFrame(targetFrame, display: true)
      window.alphaValue = 1
      window.orderFrontRegardless()
      return
    }

    if !window.isVisible {
      window.alphaValue = 0
      if movesFromBottom {
        window.setFrame(
          CatCompanionWindowPlacement.bottomOffscreenFrame(
            targetFrame: targetFrame,
            screenFrame: screenFrame(for: parentWindow)
          ),
          display: true
        )
      } else {
        window.setFrame(targetFrame, display: true)
      }
    }
    window.orderFrontRegardless()

    NSAnimationContext.runAnimationGroup { context in
      context.duration = showDuration
      context.timingFunction = CAMediaTimingFunction(name: .easeOut)
      window.animator().setFrame(targetFrame, display: true)
      window.animator().alphaValue = 1
    } completionHandler: { [weak self, weak window] in
      guard let self, self.animationID == currentAnimationID else { return }
      window?.setFrame(targetFrame, display: true)
      window?.alphaValue = 1
    }
  }

  private func hideWindow(animated: Bool) {
    guard let window else { return }

    animationID += 1
    let currentAnimationID = animationID

    guard window.isVisible else {
      window.alphaValue = 0
      suspendAnimationContent()
      return
    }

    guard animated else {
      window.orderOut(nil)
      window.alphaValue = 0
      suspendAnimationContent()
      return
    }

    let screenFrame = parentWindow.map { self.screenFrame(for: $0) }
      ?? window.screen?.frame
      ?? NSScreen.main?.frame
      ?? window.frame
    let endFrame = CatCompanionWindowPlacement.bottomOffscreenFrame(
      targetFrame: window.frame,
      screenFrame: screenFrame
    )

    NSAnimationContext.runAnimationGroup { context in
      context.duration = hideDuration
      context.timingFunction = CAMediaTimingFunction(name: .easeIn)
      window.animator().setFrame(endFrame, display: true)
      window.animator().alphaValue = 0
    } completionHandler: { [weak self, weak window] in
      guard let self, self.animationID == currentAnimationID else { return }
      window?.orderOut(nil)
      window?.alphaValue = 0
      self.suspendAnimationContent()
    }
  }

  private func suspendAnimationContent() {
    guard let window, window.contentView != nil else { return }
    window.contentView = nil
    MainWindowPerformanceSignposts.signposter.emitEvent("Cat Animation Stopped")
  }

  private func updatePosition(relativeTo parentWindow: NSWindow) {
    guard let companionWindow = window else { return }

    companionWindow.setFrame(targetFrame(relativeTo: parentWindow), display: true)
  }

  private func targetFrame(relativeTo parentWindow: NSWindow) -> NSRect {
    CatCompanionWindowPlacement.frame(
      parentFrame: parentWindow.frame,
      visibleFrame: visibleFrame(for: parentWindow)
    )
  }

  private func visibleFrame(for parentWindow: NSWindow) -> NSRect {
    if let screen = parentWindow.screen {
      return screen.visibleFrame
    }

    if let screen = NSScreen.screens.first(where: { $0.frame.intersects(parentWindow.frame) }) {
      return screen.visibleFrame
    }

    if let screen = NSScreen.main {
      return screen.visibleFrame
    }

    logger.warning("⚠️ 无法找到小猫可用屏幕，回退到主窗口范围")
    return parentWindow.frame
  }

  private func screenFrame(for parentWindow: NSWindow) -> NSRect {
    if let screen = parentWindow.screen {
      return screen.frame
    }

    if let screen = NSScreen.screens.first(where: { $0.frame.intersects(parentWindow.frame) }) {
      return screen.frame
    }

    if let screen = NSScreen.main {
      return screen.frame
    }

    logger.warning("⚠️ 无法找到小猫屏幕范围，回退到主窗口范围")
    return parentWindow.frame
  }
}

private final class CatCompanionPanel: NSPanel {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}
