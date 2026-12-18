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
  @State private var isSeeding = false
  @State private var seedStatusText: String?
  @State private var languageService: LanguageService = Services.shared.languageService
  @ObservedObject private var l10n = L10n.shared
  private let logger = Logger(label: Constants.loggerLabel("debug-window"))
  private let modelContainer: ModelContainer
  private let actionColumns = [
    GridItem(.adaptive(minimum: 180, maximum: 240), spacing: 10, alignment: .leading)
  ]

  public init(modelContainer: ModelContainer) {
    self.modelContainer = modelContainer
    logger.info(
      "🔒 检查直接粘贴权限 \(AccessibilityPermissionService.shared.checkAccessibilityPermission())"
    )
    self.accessibilityStatus = AccessibilityPermissionService.shared.checkAccessibilityPermission()
  }

  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        statusSection

        Divider()

        actionSection

        Divider()

        languageSection
      }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(minWidth: 620, minHeight: 320)
    .task {
      await monitorFrontmostApplication()
    }
  }

  private var statusSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .center, spacing: 16) {
        HStack(spacing: 8) {
          Circle()
            .fill(accessibilityIndicatorColor)
            .frame(width: 8, height: 8)

          Text(accessibilityStatusText)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .help("直接粘贴权限")

        Text("项目数: \(items.count)")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      DebugInfoRow(title: "当前前台应用", value: frontmostApplicationDescription)
      DebugInfoRow(title: "应用数据目录", value: Constants.appSupportURL.path)
    }
  }

  private var actionSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("调试操作")
        .font(.caption)
        .foregroundStyle(.secondary)

      LazyVGrid(columns: actionColumns, alignment: .leading, spacing: 10) {
        DebugActionButton(title: "打开偏好设置", systemImage: "gearshape") {
          showPreferencesWindow()
        }

        DebugActionButton(title: "打开 Playground", systemImage: "hammer") {
          openWindow(id: "playground")
        }

        DebugActionButton(title: "猫咪动作预览", systemImage: "play.rectangle") {
          openWindow(id: "cat-sprite-debug")
        }

        DebugActionButton(title: "打开数据库", systemImage: "cylinder.split.1x2") {
          openWindow(id: "database")
        }

        DebugActionButton(title: l10n["usage_stats.open"], systemImage: "chart.bar.xaxis") {
          WindowPresenter.showWindow(id: "statistics") {
            openWindow(id: "statistics")
          }
        }

        DebugActionButton(title: "查看 UserDefaults", systemImage: "list.bullet.rectangle") {
          openWindow(id: "userdefaults")
        }

        DebugActionButton(title: "打开应用数据目录", systemImage: "folder") {
          openAppDataDirectory()
        }

        DebugActionButton(title: "检查辅助功能权限", systemImage: "checkmark.shield") {
          accessibilityStatus = AccessibilityPermissionService.shared
            .checkAccessibilityPermission()
        }

        DebugActionButton(title: "预览权限引导弹窗", systemImage: "accessibility") {
          AccessibilityPermissionService.shared.presentPermissionPromptPreview(initialGranted: false)
        }

        DebugActionButton(title: "预览已授权弹窗", systemImage: "checkmark.circle") {
          AccessibilityPermissionService.shared.presentPermissionPromptPreview(initialGranted: true)
        }

        DebugActionButton(title: "清除历史记录", systemImage: "trash") {
          Task {
            await Services.shared.clipRecordStorageService.eraseHistory()
          }
        }

        DebugActionButton(
          title: isSeeding ? "Seed Data 执行中…" : "执行 Seed Data",
          systemImage: "tray.and.arrow.down"
        ) {
          runSeedData()
        }
        .disabled(isSeeding)

        DebugActionButton(title: "清空 UserDefaults", systemImage: "trash.slash") {
          Defaults.removeAll()
        }
      }
      .buttonStyle(.bordered)

      if let seedStatusText {
        Text(seedStatusText)
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
  }

  private var languageSection: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text("语言设置")
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(width: 84, alignment: .leading)

      Picker("语言", selection: $languageService.currentLanguage) {
        ForEach(LanguageService.Language.allCases) { language in
          Text(language.displayName).tag(language)
        }
      }
      .pickerStyle(.segmented)
      .frame(minWidth: 260, idealWidth: 320)

      Spacer(minLength: 0)
    }
  }

  private var accessibilityIndicatorColor: Color {
    guard let accessibilityStatus else { return .gray }
    return accessibilityStatus ? .green : .red
  }

  private var accessibilityStatusText: String {
    switch accessibilityStatus {
    case .some(true):
      return "直接粘贴权限已启用"
    case .some(false):
      return "直接粘贴权限未启用"
    case .none:
      return "直接粘贴权限未知"
    }
  }

  private func showPreferencesWindow() {
    let isPreferencesWindowOpen = NSApp.windows.contains {
      $0.identifier?.rawValue == "preferences"
    }

    if !isPreferencesWindowOpen {
      openWindow(id: "preferences")
      return
    }

    NSApp.windows.first(where: { $0.identifier?.rawValue == "preferences" })?
      .makeKeyAndOrderFront(nil)
  }

  private func openAppDataDirectory() {
    do {
      try FileManager.default.createDirectory(
        at: Constants.appSupportURL,
        withIntermediateDirectories: true
      )
      NSWorkspace.shared.open(Constants.appSupportURL)
      logger.info("📂 打开应用数据目录: \(Constants.appSupportURL.path)")
    } catch {
      logger.error("❌ 打开应用数据目录失败: \(error.localizedDescription)")
    }
  }

  private func runSeedData() {
    guard !isSeeding else { return }

    isSeeding = true
    seedStatusText = "Seed Data 执行中…"

    let seeder = SeedDataService(modelContainer: modelContainer)
    Task {
      let didSeed = await seeder.seed(force: true)

      await MainActor.run {
        isSeeding = false
        seedStatusText = didSeed ? "Seed Data 已写入。" : "Seed Data 执行失败，请查看日志。"
      }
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

private struct DebugInfoRow: View {
  let title: String
  let value: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(title)
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(width: 84, alignment: .leading)

      Text(value)
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(2)
        .truncationMode(.middle)
        .textSelection(.enabled)
        .help(value)
    }
  }
}

private struct DebugActionButton: View {
  let title: String
  let systemImage: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Label(title, systemImage: systemImage)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lineLimit(1)
        .minimumScaleFactor(0.85)
    }
    .frame(maxWidth: .infinity)
    .help(title)
  }
}
