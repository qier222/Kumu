import Defaults
import SwiftUI

struct PreferencesAboutView: View {
  @ObservedObject private var l10n = L10n.shared
  @Default(.showInMenuBar) private var showInMenuBar: Bool
  @Default(.playSound) private var playSound: Bool
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  private var versionText: String {
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    // build 对应 CFBundleVersion，即构建版本号。
    let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    return "Version \(version) (\(build))"
  }

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        let appIcon = NSApplication.shared.applicationIconImage ?? NSImage(named: "logo")!
        Image(nsImage: appIcon)
          .resizable()
          .frame(width: 128, height: 128)
          .padding(.bottom, 2)

        Text(Constants.appName)
          .font(.system(size: 24, weight: .bold))
          .foregroundColor(.primary)

        Text(versionText)
        .foregroundColor(.secondary)
        .padding(.top, 4)

        Text("Copyright © 2025 0xTangerine Studio. All rights reserved.")
          .foregroundColor(.secondary.opacity(0.6))
          .font(.caption)
          .padding(.top, 4)

        HStack {
          Button(L10n.shared["general.visit_website"]) {
            NSWorkspace.shared.open(Constants.websiteURL)
          }
          Button(L10n.shared["general.contact_us"]) {
            NSWorkspace.shared.open(Constants.supportEmailURL)
          }
          Button(L10n.shared["general.privacy_policy"]) {
            NSWorkspace.shared.open(Constants.privacyPolicyURL)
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
