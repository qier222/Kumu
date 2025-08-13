import AppKit
import SwiftUI

struct AppFilterPreferencesView: View {
  @Environment(AppState.self) private var appState

  private var appFilterService: AppFilterService? {
    appState.appFilterService
  }

  @State private var isShowingAddAppDialog = false

  var body: some View {
    VStack(spacing: 0) {
      // 内容区域
      if let appFilterService = appFilterService {
        ScrollView {
          VStack(spacing: 16) {
            // 添加应用按钮
            HStack {
              Spacer()

              Button(
                action: {
                  isShowingAddAppDialog = true
                },
                label: {
                  HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("添加应用")
                  }
                  .font(.system(size: 13, weight: .medium))
                }
              )
              .buttonStyle(.borderedProminent)
            }

            // 过滤应用列表
            if appFilterService.filteredApps.isEmpty {
              VStack(spacing: 12) {
                Image(systemName: "app.badge.checkmark")
                  .font(.system(size: 48))
                  .foregroundColor(.secondary)
                Text("暂无过滤应用")
                  .font(.headline)
                  .foregroundColor(.secondary)
                Text("点击上方的\"添加应用\"按钮来添加需要过滤的应用")
                  .font(.caption)
                  .foregroundColor(.secondary)
                  .multilineTextAlignment(.center)
              }
              .padding(.vertical, 40)
            } else {
              LazyVStack(spacing: 8) {
                ForEach(appFilterService.filteredApps, id: \.bundleId) { app in
                  AppFilterRow(app: app)
                }
              }
            }
          }
          .padding(20)
        }
        .sheet(
          isPresented: $isShowingAddAppDialog,
          content: {
            AddAppFilterDialog(
              appFilterService: appFilterService,
              isPresented: $isShowingAddAppDialog
            )
          })
      } else {
        VStack(spacing: 12) {
          ProgressView()
          Text("过滤服务加载中...")
            .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
  }
}

struct AppFilterRow: View {
  let app: FilteredApp
  @Environment(AppState.self) private var appState

  private var appFilterService: AppFilterService? {
    appState.appFilterService
  }

  var body: some View {
    HStack(spacing: 12) {
      // 应用图标（运行时动态获取）
      if let nsImage = AppIconProvider.icon(forBundleId: app.bundleId) {
        Image(nsImage: nsImage)
          .resizable()
          .frame(width: 24, height: 24)
      } else {
        Image(systemName: "app.fill")
          .font(.title2)
          .foregroundColor(.secondary)
          .frame(width: 24, height: 24)
      }

      // 应用信息
      VStack(alignment: .leading, spacing: 2) {
        Text(app.name)
          .font(.system(size: 13, weight: .medium))
        Text(app.bundleId)
          .font(.system(size: 11))
          .foregroundColor(.secondary)
      }

      Spacer()

      // 删除按钮
      Button(
        action: {
          appFilterService?.removeFilteredApp(app)
        },
        label: {
          Image(systemName: "minus.circle.fill")
            .foregroundColor(.red)
            .font(.system(size: 16))
        }
      )
      .buttonStyle(.plain)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
    .background(Color.blue.opacity(0.1))
    .cornerRadius(8)
  }
}

struct AddAppFilterDialog: View {
  let appFilterService: AppFilterService
  @Binding var isPresented: Bool
  @State private var bundleId = ""
  @State private var appName = ""
  @State private var selectedPresetApp: FilteredApp?

  var body: some View {
    VStack(spacing: 16) {
      Text("添加过滤应用")
        .font(.headline)

      Divider()

      // 手动输入
      VStack(alignment: .leading, spacing: 8) {
        Text("或手动输入:")
          .font(.subheadline)
          .fontWeight(.medium)

        HStack {
          Text("应用名称:")
            .frame(width: 80, alignment: .leading)
          TextField("例如: 1Password", text: $appName)
            .textFieldStyle(.roundedBorder)
        }

        HStack {
          Text("Bundle ID:")
            .frame(width: 80, alignment: .leading)
          TextField("例如: com.1password.1password7", text: $bundleId)
            .textFieldStyle(.roundedBorder)
        }
      }

      // 按钮
      HStack {
        Button("取消") {
          isPresented = false
        }
        .buttonStyle(.bordered)

        Spacer()

        Button("添加") {
          if !bundleId.isEmpty && !appName.isEmpty {
            appFilterService.addFilteredApp(
              bundleId: bundleId,
              name: appName
            )
            isPresented = false
          }
        }
        .buttonStyle(.borderedProminent)
        .disabled(bundleId.isEmpty || appName.isEmpty)
      }
    }
    .padding()
    .frame(width: 400)
  }
}
