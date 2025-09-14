import AppKit
import SwiftUI

struct IgnoreRulesPreferencesView: View {

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        GroupBox(
          label: VStack(alignment: .leading, spacing: 2) {
            Text("忽略应用").font(.system(size: 13, weight: .semibold))
            Text("不保存从以下应用复制的内容")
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
              IgnoreApplicationRow(app: app)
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
          selectApplication()
        } label: {
          Text("添加应用")
        }
        .buttonStyle(.borderedProminent)
      }.padding(.horizontal, 20)
    }
  }

  private func selectApplication() {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.canChooseFiles = true
    panel.allowedContentTypes = [.application]
    panel.title = "选择应用"
    panel.message = "请选择一个要添加到忽略列表的应用"

    panel.begin { response in
      if response == .OK, let url = panel.url {
        addApplication(from: url)
      }
    }
  }

  private func addApplication(from url: URL) {
    // 获取应用的 bundle identifier 和名称
    guard let bundle = Bundle(url: url),
      let bundleId = bundle.bundleIdentifier,
      let appName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String ?? bundle.object(
        forInfoDictionaryKey: "CFBundleDisplayName") as? String
    else {
      print("❌ 无法获取应用信息: \(url.path)")
      return
    }

    // 添加到忽略列表
    Services.shared.ignoreAppsService.addIgnoreApp(bundleId: bundleId, name: appName)
  }
}

private struct IgnoreApplicationRow: View {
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
          .font(.system(size: 14, weight: .regular))
          .foregroundColor(.primary)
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
