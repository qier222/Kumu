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

        Text("Copyright © 2026 0xTangerine Studio. All rights reserved.")
          .foregroundColor(.secondary.opacity(0.6))
          .font(.caption)
          .padding(.top, 4)

        HStack {
          Button(L10n.shared["general.check_for_updates"]) {
            Services.shared.softwareUpdateService.checkForUpdates()
          }
          Button(L10n.shared["general.visit_website"]) {
            NSWorkspace.shared.open(Constants.githubRepositoryURL)
          }
          Button(L10n.shared["general.send_feedback"]) {
            NSWorkspace.shared.open(Constants.feedbackURL)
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
