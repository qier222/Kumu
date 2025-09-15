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
          .padding(.bottom, 2)

        Text("Clipo")
          .font(.system(size: 24, weight: .bold))
          .foregroundColor(.primary)

        Text(
          "\(String(localized: "prefs.version")) \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")"
        )
        .foregroundColor(.secondary)
        .padding(.top, 4)

        Text("Copyright © 2025 Clipo. All rights reserved.")
          .foregroundColor(.secondary.opacity(0.6))
          .font(.caption)
          .padding(.top, 4)

        HStack {
          Button(String(localized: "general.visit_website")) {
            if let url = URL(string: "https://getclipo.com") {
              NSWorkspace.shared.open(url)
            }
          }
          Button(String(localized: "general.contact_us")) {
            if let url = URL(string: "mailto:support@getclipo.com") {
              NSWorkspace.shared.open(url)
            }
          }
          Button(String(localized: "general.check_for_updates")) {
            // TODO: Check for updates
          }
        }
        .padding(.top, 36)
      }
      .padding(.horizontal, 20)
      .padding(.top, 40)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}
