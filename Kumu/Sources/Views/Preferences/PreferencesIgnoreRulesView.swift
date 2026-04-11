import Defaults
import AppKit
import Logging
import SwiftUI

struct PreferencesIgnoreRulesView: View {
  private let logger = Logger(label: Constants.loggerLabel("preferences-ignore-rules-view"))
  @Default(.saveRemoteClipboardContent) private var saveRemoteClipboardContent: Bool

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        GroupBox(
          label: VStack(alignment: .leading, spacing: 2) {
            Text(String(localized: "prefs.remote_clipboard"))
              .font(.system(size: 13, weight: .semibold))

            Text(String(localized: "prefs.remote_clipboard_desc"))
              .font(.system(size: 11, weight: .regular))
              .foregroundColor(.secondary)
          }.padding(.bottom, 6)
        ) {
          VStack(spacing: 0) {
            PreferenceToggleRow(
              title: String(localized: "prefs.save_remote_clipboard_content"),
              isOn: $saveRemoteClipboardContent
            )
          }
          .padding(.horizontal, 5)
          .padding(.vertical, -5)
        }

        GroupBox(
          label: VStack(alignment: .leading, spacing: 2) {
            Text(String(localized: "prefs.ignore_apps"))
              .font(.system(size: 13, weight: .semibold))

            Text(String(localized: "prefs.ignore_apps_desc"))
              .font(.system(size: 11, weight: .regular))
              .foregroundColor(.secondary)
          }.padding(.bottom, 6)
        ) {

          // List of ignored applications
          VStack(spacing: 0) {
            ForEach(
              Array(Services.shared.ignoreAppsService.ignoreApps.enumerated()),
              id: \.element.bundleId
            ) { index, app in
              IgnoreAppRow(app: app)
              if index < Services.shared.ignoreAppsService.ignoreApps.count - 1 {
                Divider()
              }
            }
          }
          .padding(.horizontal, 5)
          .padding(.vertical, -5)
        }
      }
      .padding(.horizontal, 20)

      // Add application button
      HStack {
        Spacer()
        Button {
          selectApp()
        } label: {
          Text(String(localized: "prefs.add_app"))
        }
      }.padding(.horizontal, 20)
    }
  }

  private func selectApp() {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.canChooseFiles = true
    panel.allowedContentTypes = [.application]
    panel.title = String(localized: "prefs.select_ignore_app")
    panel.message = String(localized: "prefs.select_ignore_app_desc")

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
        // Icon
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

        // Name
        Text(app.name)
      }

      Spacer()

      // Remove button
      Button {
        Services.shared.ignoreAppsService.removeIgnoreApp(app)
      } label: {
        Image(systemName: "minus.circle")
          .font(.system(size: 12, weight: .medium))
          .foregroundColor(.secondary)
      }
      .buttonStyle(.plain)
    }.frame(height: 42)
  }
}
