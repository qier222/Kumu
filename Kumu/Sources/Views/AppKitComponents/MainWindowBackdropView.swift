import AppKit
import SwiftUI

enum MainWindowAppearance {
  static let cornerRadius: CGFloat = 26
  static let outerBorderWidth: CGFloat = 0.5
  static let insideBorderWidth: CGFloat = 1
  static let panelStyleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel]
  static let backdropMaterial: NSVisualEffectView.Material = .menu
  static let backdropTintViewIdentifier = NSUserInterfaceItemIdentifier(
    "main-window.backdrop-tint"
  )
  static let dottedGridViewIdentifier = NSUserInterfaceItemIdentifier(
    "main-window.dotted-grid"
  )
  static let insideBorderViewIdentifier = NSUserInterfaceItemIdentifier(
    "main-window.inside-border"
  )
  static let dottedGridSpacing: CGFloat = 12
  static let dottedGridDotDiameter: CGFloat = 2.4
  static let dottedGridEdgeInset: CGFloat = 8
  static let dottedGridOpacity: CGFloat = 0.04
  static let darkDottedGridOpacity: CGFloat = 0.04

  static func backdropTintColor(for appearance: NSAppearance) -> NSColor {
    isDarkAppearance(appearance)
      ? NSColor.black.withAlphaComponent(0.42)
      : NSColor.white.withAlphaComponent(0.64)
  }

  static func outerBorderColor(for appearance: NSAppearance) -> NSColor {
    isDarkAppearance(appearance)
      ? NSColor.white.withAlphaComponent(0.10)
      : NSColor.black.withAlphaComponent(0.04)
  }

  static func insideBorderColor(for appearance: NSAppearance) -> NSColor {
    isDarkAppearance(appearance)
      ? NSColor.white.withAlphaComponent(0.08)
      : NSColor.white.withAlphaComponent(0.16)
  }

  static func dottedGridColor(for appearance: NSAppearance) -> NSColor {
    isDarkAppearance(appearance) ? .white : .black
  }

  static func dottedGridOpacity(for appearance: NSAppearance) -> CGFloat {
    isDarkAppearance(appearance) ? darkDottedGridOpacity : dottedGridOpacity
  }

  static func configure(_ panel: NSPanel) {
    panel.styleMask = panelStyleMask
    panel.level = .statusBar
    panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.titleVisibility = .hidden
    panel.titlebarAppearsTransparent = true
  }

  static func configure(_ backdropView: MainWindowBackdropAppKitView, appearance: NSAppearance) {
    backdropView.wantsLayer = true
    backdropView.layer?.cornerRadius = cornerRadius
    backdropView.layer?.cornerCurve = .continuous
    backdropView.layer?.masksToBounds = true
    backdropView.layer?.borderWidth = outerBorderWidth
    backdropView.layer?.borderColor = outerBorderColor(for: appearance).cgColor
  }

  static func configure(_ visualEffectView: NSVisualEffectView, appearance: NSAppearance) {
    visualEffectView.material = backdropMaterial
    visualEffectView.blendingMode = .behindWindow
    visualEffectView.state = .active
    visualEffectView.appearance = NSAppearance(
      named: isDarkAppearance(appearance) ? .darkAqua : .aqua
    )
  }

  static func configureBackdropTint(_ tintView: NSView, appearance: NSAppearance) {
    tintView.identifier = backdropTintViewIdentifier
    tintView.wantsLayer = true
    tintView.layer?.backgroundColor = backdropTintColor(for: appearance).cgColor
  }

  static func configureDottedGrid(_ gridView: MainWindowDottedGridView, appearance: NSAppearance) {
    gridView.identifier = dottedGridViewIdentifier
    gridView.spacing = dottedGridSpacing
    gridView.dotDiameter = dottedGridDotDiameter
    gridView.dotColor = dottedGridColor(for: appearance)
    gridView.alphaValue = dottedGridOpacity(for: appearance)
    gridView.needsDisplay = true
  }

  static func configureInsideBorder(_ borderView: NSView, appearance: NSAppearance) {
    borderView.identifier = insideBorderViewIdentifier
    borderView.wantsLayer = true
    borderView.layer?.backgroundColor = NSColor.clear.cgColor
    borderView.layer?.cornerRadius = max(cornerRadius - outerBorderWidth, 0)
    borderView.layer?.cornerCurve = .continuous
    borderView.layer?.masksToBounds = true
    borderView.layer?.borderWidth = insideBorderWidth
    borderView.layer?.borderColor = insideBorderColor(for: appearance).cgColor
  }

  private static func isDarkAppearance(_ appearance: NSAppearance) -> Bool {
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
  }
}

final class MainWindowDottedGridView: NSView {
  var spacing: CGFloat = MainWindowAppearance.dottedGridSpacing {
    didSet { needsDisplay = true }
  }

  var dotDiameter: CGFloat = MainWindowAppearance.dottedGridDotDiameter {
    didSet { needsDisplay = true }
  }

  var dotColor: NSColor = .black {
    didSet { needsDisplay = true }
  }

  override var isFlipped: Bool {
    true
  }

  override func hitTest(_: NSPoint) -> NSView? {
    nil
  }

  func dotCenters(in rect: NSRect) -> [NSPoint] {
    let xCenters = dotCenters(along: rect.width).map { rect.minX + $0 }
    let yCenters = dotCenters(along: rect.height).map { rect.minY + $0 }
    guard !xCenters.isEmpty, !yCenters.isEmpty else {
      return []
    }

    let canOmitCornerDots = xCenters.count > 1 && yCenters.count > 1
    let lastXIndex = xCenters.index(before: xCenters.endIndex)
    let lastYIndex = yCenters.index(before: yCenters.endIndex)

    return xCenters.enumerated().flatMap { xIndex, x in
      yCenters.enumerated().compactMap { yIndex, y in
        let isCornerDot =
          canOmitCornerDots
          && (xIndex == 0 || xIndex == lastXIndex)
          && (yIndex == 0 || yIndex == lastYIndex)

        guard !isCornerDot else {
          return nil
        }

        return NSPoint(x: x, y: y)
      }
    }
  }

  override func draw(_ dirtyRect: NSRect) {
    super.draw(dirtyRect)

    guard spacing > 0, dotDiameter > 0 else {
      return
    }

    dotColor.setFill()

    let radius = dotDiameter / 2
    let visibleRect = dirtyRect.insetBy(dx: -radius, dy: -radius)

    for center in dotCenters(in: bounds) where visibleRect.contains(center) {
      NSBezierPath(
        ovalIn: NSRect(
          x: center.x - radius,
          y: center.y - radius,
          width: dotDiameter,
          height: dotDiameter
        )
      ).fill()
    }
  }

  private func dotCenters(along length: CGFloat) -> [CGFloat] {
    guard length.isFinite, length > 0, spacing.isFinite, spacing > 0 else {
      return []
    }

    let radius = dotDiameter / 2
    let edgeInset = min(
      MainWindowAppearance.dottedGridEdgeInset,
      max((length - dotDiameter) / 2, 0)
    )
    let firstCenter = edgeInset + radius
    let lastCenter = length - edgeInset - radius

    guard lastCenter > firstCenter else {
      return [length / 2]
    }

    let availableLength = lastCenter - firstCenter
    let intervalCount = max(Int(floor(availableLength / spacing)), 1)
    let adjustedSpacing = availableLength / CGFloat(intervalCount)

    return (0...intervalCount).map { index in
      firstCenter + CGFloat(index) * adjustedSpacing
    }
  }
}

private final class MainWindowBorderView: NSView {
  override func hitTest(_: NSPoint) -> NSView? {
    nil
  }
}

final class MainWindowBackdropAppKitView: NSView {
  private let visualEffectView = NSVisualEffectView()
  private let tintView = NSView()
  private let dottedGridView = MainWindowDottedGridView()
  private let insideBorderView = MainWindowBorderView()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    setup()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setup()
  }

  override func layout() {
    super.layout()
    visualEffectView.frame = bounds
    tintView.frame = bounds
    dottedGridView.frame = bounds
    insideBorderView.frame = bounds.insetBy(
      dx: MainWindowAppearance.outerBorderWidth,
      dy: MainWindowAppearance.outerBorderWidth
    )
  }

  func updateAppearance() {
    let appearance = effectiveAppearance
    MainWindowAppearance.configure(self, appearance: appearance)
    MainWindowAppearance.configure(visualEffectView, appearance: appearance)
    MainWindowAppearance.configureBackdropTint(tintView, appearance: appearance)
    MainWindowAppearance.configureDottedGrid(dottedGridView, appearance: appearance)
    MainWindowAppearance.configureInsideBorder(insideBorderView, appearance: appearance)
  }

  override func viewDidChangeEffectiveAppearance() {
    super.viewDidChangeEffectiveAppearance()
    updateAppearance()
  }

  private func setup() {
    updateAppearance()

    visualEffectView.frame = bounds
    visualEffectView.autoresizingMask = [.width, .height]
    tintView.frame = bounds
    tintView.autoresizingMask = [.width, .height]
    dottedGridView.frame = bounds
    dottedGridView.autoresizingMask = [.width, .height]
    insideBorderView.frame = bounds.insetBy(
      dx: MainWindowAppearance.outerBorderWidth,
      dy: MainWindowAppearance.outerBorderWidth
    )
    insideBorderView.autoresizingMask = [.width, .height]

    addSubview(visualEffectView)
    addSubview(tintView)
    addSubview(dottedGridView)
    addSubview(insideBorderView)
  }
}

struct MainWindowBackdropView: NSViewRepresentable {
  func makeNSView(context _: Context) -> MainWindowBackdropAppKitView {
    MainWindowBackdropAppKitView()
  }

  func updateNSView(_ nsView: MainWindowBackdropAppKitView, context _: Context) {
    nsView.updateAppearance()
  }
}
