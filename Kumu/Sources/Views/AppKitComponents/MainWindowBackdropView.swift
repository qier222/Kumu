import AppKit

enum MainWindowAppearance {
  static let cornerRadius: CGFloat = 26
  static let panelStyleMask: NSWindow.StyleMask = [.borderless, .utilityWindow, .nonactivatingPanel]
  static let backdropMaterial: NSVisualEffectView.Material = .menu
  static let backdropBlendingMode: NSVisualEffectView.BlendingMode = .behindWindow

  static func configure(_ panel: NSPanel) {
    panel.styleMask = panelStyleMask
    CrossApplicationOverlayPanelPolicy.apply(to: panel)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
  }
}
