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
  private let logger = Logger(label: "com.getclipo.debug-window")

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
          Button("查看 UserDefaults") {
            openWindow(id: "userdefaults")
          }
          Button("检查辅助功能权限") {
            accessibilityStatus = AccessibilityPermissionService.shared
              .checkAccessibilityPermission()
          }
          Button("清空剪贴板历史记录") {
            Services.shared.clipRecordStorageService.clear()
          }
          Button("清空 UserDefaults") {
            Defaults.removeAll()
          }
        }
        .buttonStyle(.borderedProminent)
      }

      Spacer()
    }
    .padding(16)
    .frame(minWidth: 420, minHeight: 220)
  }
}
