import AppKit
import Defaults
import Logging
import SwiftData
import SwiftUI

public struct DebugWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Environment(\.openWindow) private var openWindow
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var items: [ClipRecord]
  @State private var accessibilityStatus: Bool?
  @State private var frontmostApplicationDescription: String = Self.makeFrontmostApplicationDescription()
  @State private var languageService: LanguageService = Services.shared.languageService
  @ObservedObject private var l10n = L10n.shared
  private let logger = Logger(label: Constants.loggerLabel("debug-window"))

  public init() {
    logger.info("🔒 检查辅助功能权限 \(AXIsProcessTrusted())")
    self.accessibilityStatus = AccessibilityPermissionService.shared.checkAccessibilityPermission()
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(spacing: 8) {
        HStack {
          Circle()
            .fill(accessibilityStatus == nil ? .gray : accessibilityStatus! ? .green : .red)
            .frame(width: 8, height: 8)
          Text("辅助功能权限")
            .font(.caption)
            .foregroundColor(.secondary)
        }

        Text("项目数: \(items.count)")
          .font(.caption)
          .foregroundColor(.secondary)

        Text("当前前台应用: \(frontmostApplicationDescription)")
          .font(.caption)
          .foregroundColor(.secondary)
      }

      Divider()

      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Button("打开偏好设置") {
            let isPreferencesWindowOpen = NSApp.windows.contains {
              $0.identifier?.rawValue == "preferences"
            }
            if !isPreferencesWindowOpen {
              openWindow(id: "preferences")
            } else {
              NSApp.windows.first(where: { $0.identifier?.rawValue == "preferences" })?
                .makeKeyAndOrderFront(nil)
            }
          }
          Button("打开Playground") {
            openWindow(id: "playground")
          }
          Button("打开数据库") {
            openWindow(id: "database")
          }
          Button(L10n.shared["usage_stats.open"]) {
            WindowPresenter.showWindow(id: "statistics") {
              openWindow(id: "statistics")
            }
          }
          Button("查看 UserDefaults") {
            openWindow(id: "userdefaults")
          }
          Button("检查辅助功能权限") {
            accessibilityStatus = AccessibilityPermissionService.shared
              .checkAccessibilityPermission()
          }
          Button("清空剪贴板历史记录") {
            Task {
              await Services.shared.clipRecordStorageService.clear()
            }
          }
          Button("清空 UserDefaults") {
            Defaults.removeAll()
          }
        }
        .buttonStyle(.borderedProminent)

        // 语言切换区域
        HStack {
          Text("语言设置")
            .font(.caption)
            .foregroundColor(.secondary)

          Picker("语言", selection: $languageService.currentLanguage) {
            ForEach(LanguageService.Language.allCases) { language in
              Text(language.displayName).tag(language)
            }
          }
          .pickerStyle(.segmented)
          .frame(width: 200)

          Spacer()
        }
        .padding(.top, 8)
      }

      Spacer()
    }
    .padding(16)
    .frame(minWidth: 420, minHeight: 220)
    .task {
      await monitorFrontmostApplication()
    }
  }

  @MainActor
  private func monitorFrontmostApplication() async {
    frontmostApplicationDescription = Self.makeFrontmostApplicationDescription()

    while !Task.isCancelled {
      try? await Task.sleep(for: .seconds(1))
      frontmostApplicationDescription = Self.makeFrontmostApplicationDescription()
    }
  }

  private static func makeFrontmostApplicationDescription() -> String {
    guard let app = NSWorkspace.shared.frontmostApplication else {
      return "未知"
    }

    let name = app.localizedName ?? "未知"
    let bundleId = app.bundleIdentifier ?? "无 Bundle ID"
    return "\(name) (\(bundleId))"
  }
}
