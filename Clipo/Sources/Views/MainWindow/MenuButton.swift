import AppKit
import Logging
import SwiftUI

public struct MainWindowMenuButton: View {
  func handleOpenMenu() {
    guard let window = NSApp.keyWindow, let contentView = window.contentView else { return }
    let menu = NSMenu()
    menu.addItem(
      NSMenuItem(title: "Open Preferences", action: nil, keyEquivalent: ""))
    menu.addItem(
      NSMenuItem(title: "Pause Monitoring", action: nil, keyEquivalent: ""))
    menu.addItem(
      NSMenuItem(title: "Open Website", action: nil, keyEquivalent: ""))
    let contentViewFrame = contentView.frame
    let menuWidth = menu.size.width
    let contentViewPoint = CGPoint(
      x: contentViewFrame.width - menuWidth - 8,
      y: -100
    )
    menu.popUp(positioning: nil, at: contentViewPoint, in: contentView)
  }

  public var body: some View {
    Button(action: handleOpenMenu) {
      Image(systemName: "ellipsis")
        .foregroundColor(.primary)
        .font(.system(size: 13, weight: .semibold))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    .buttonBorderShape(.circle)
    .buttonStyle(.glass)
    .frame(width: 36, height: 36, alignment: .center)
  }
}
