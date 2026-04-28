import AppKit
import Defaults
import Logging
import SwiftUI

struct PreferencesIgnoreRulesView: View {
    @ObservedObject private var l10n = L10n.shared
    private let logger = Logger(label: Constants.loggerLabel("preferences-ignore-rules-view"))
    @Default(.saveRemoteClipboardContent) private var saveRemoteClipboardContent: Bool

    var body: some View {
        Form {
            Section(L10n.shared["prefs.remote_clipboard"]) {
                Text(L10n.shared["prefs.remote_clipboard_desc"])
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle(
                    L10n.shared["prefs.save_remote_clipboard_content"],
                    isOn: $saveRemoteClipboardContent
                )
            }

      Section {
        Text(L10n.shared["prefs.ignore_apps_desc"])
          .font(.caption)
          .foregroundStyle(.secondary)

        ForEach(Services.shared.ignoreAppsService.ignoreApps, id: \.bundleId) { app in
          IgnoreAppRow(app: app)
        }
      } header: {
        Text(L10n.shared["prefs.ignore_apps"])
      } footer: {
        HStack {
          Spacer()

                    Button {
                        selectApp()
                    } label: {
                        Text(L10n.shared["prefs.add_app"])
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func selectApp() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.application]
        panel.title = L10n.shared["prefs.select_ignore_app"]
        panel.message = L10n.shared["prefs.select_ignore_app_desc"]

        panel.begin { response in
            if response == .OK, let url = panel.url {
                addApp(from: url)
            }
        }
    }

    private func addApp(from url: URL) {
        // 获取应用的 bundle identifier 和名称
        guard let bundle = Bundle(url: url),
              let bundleId = bundle.bundleIdentifier,
              let appName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String ?? bundle.object(
                  forInfoDictionaryKey: "CFBundleDisplayName") as? String
        else {
            logger.error("❌ unable to get app info: \(url.path)")
            return
        }

        // 添加到忽略列表
        Services.shared.ignoreAppsService.addIgnoreApp(bundleId: bundleId, name: appName)
        logger.info("✅ added to ignore list: \(appName) (\(bundleId))")
    }
}

private struct IgnoreAppRow: View {
    let app: IgnoreApp

    var body: some View {
        HStack {
            HStack {
                if let nsImage = AppIconProvider.icon(forBundleId: app.bundleId) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .frame(width: 24, height: 24)
                } else {
                    Image(systemName: "questionmark.app")
                        .font(.title2)
                        .foregroundColor(.secondary)
                        .frame(width: 24, height: 24)
                }

                Text(app.name)
            }

            Spacer()

            Button {
                Services.shared.ignoreAppsService.removeIgnoreApp(app)
            } label: {
                Image(systemName: "minus.circle")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}
