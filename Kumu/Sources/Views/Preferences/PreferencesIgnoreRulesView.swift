import AppKit
import Defaults
import Logging
import SwiftUI
import UniformTypeIdentifiers

struct PreferencesIgnoreRulesView: View {
  @ObservedObject private var l10n = L10n.shared
  @Default(.saveRemoteClipboardContent) private var saveRemoteClipboardContent: Bool
  @State private var ignoreAppsService = Services.shared.ignoreAppsService
  @State private var isSelectingApp = false
  private let logger = Logger(label: Constants.loggerLabel("preferences-ignore-rules-view"))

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

        ForEach(ignoreAppsService.ignoreApps, id: \.bundleId) { app in
          IgnoreAppRow(app: app)
        }
      } header: {
        Text(L10n.shared["prefs.ignore_apps"])
      } footer: {
        HStack {
          Spacer()

          Button {
            isSelectingApp = true
          } label: {
            Text(L10n.shared["prefs.add_app"])
          }
          .buttonStyle(.bordered)
        }
      }
    }
    .formStyle(.grouped)
    .fileImporter(
      isPresented: $isSelectingApp,
      allowedContentTypes: [.application],
      allowsMultipleSelection: false
    ) { result in
      handleAppSelection(result)
    }
  }

  private func handleAppSelection(_ result: Result<[URL], Error>) {
    switch result {
    case .success(let urls):
      guard let url = urls.first else { return }
      addApp(from: url)
    case .failure(let error):
      logger.error("❌ 选择忽略应用失败: \(error.localizedDescription)")
    }
  }

  private func addApp(from url: URL) {
    let didStartAccessing = url.startAccessingSecurityScopedResource()
    defer {
      if didStartAccessing {
        url.stopAccessingSecurityScopedResource()
      }
    }

    // 在沙盒内只读取用户选中的应用包信息，不保留文件访问权限。
    guard
      let bundle = Bundle(url: url),
      let bundleId = bundle.bundleIdentifier,
      let appName =
        bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
    else {
      logger.error("❌ 无法读取应用信息: \(url.path)")
      return
    }

    ignoreAppsService.addIgnoreApp(bundleId: bundleId, name: appName)
    logger.info("✅ 已加入忽略列表: \(appName) (\(bundleId))")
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
