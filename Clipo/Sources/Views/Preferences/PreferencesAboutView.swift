import Defaults
import SwiftUI

struct PreferencesAboutView: View {
  @Default(.showInMenuBar) private var showInMenuBar: Bool
  @Default(.playSound) private var playSound: Bool
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        let appIcon = NSApplication.shared.applicationIconImage ?? NSImage(named: "logo")!
        Image(nsImage: appIcon)
          .resizable()
          .frame(width: 128, height: 128)

        Text("Clipo")
          .font(.system(size: 24, weight: .bold))
          .foregroundColor(.primary)

        Text(
          "Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")"
        )
        .foregroundColor(.secondary)
        .padding(.top, 4)

        Text("Copyright © 2025 Clipo. All rights reserved.")
          .foregroundColor(.secondary.opacity(0.6))
          .font(.caption)
          .padding(.top, 4)

        HStack {
          Button("Visit Website") {
            if let url = URL(string: "https://getclipo.com") {
              NSWorkspace.shared.open(url)
            }
          }
          Button("Contact Us") {
            if let url = URL(string: "mailto:support@getclipo.com") {
              NSWorkspace.shared.open(url)
            }
          }
          Button("Check for Updates") {
            // TODO: Check for updates
          }
        }
        .padding(.top, 32)
      }
      .padding(.horizontal, 20)
      .padding(.vertical, 20)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}
