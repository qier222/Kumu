import AppKit
import SwiftData
import SwiftUI

public struct DebugWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Environment(\.openWindow) private var openWindow
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var items: [ClipRecord]
  @State private var accessibilityStatus: Bool?

  public init() {}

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
          Button("打开数据库") {
            openWindow(id: "database")
          }
          Button("检查辅助功能权限") {
            accessibilityStatus = Services.shared.pasteService.checkAccessibilityPermission()
          }
          Button("清空剪贴板历史记录") {
            Services.shared.clipboardStorageService.clear()
          }
          Button("打开偏好设置") {
            openWindow(id: "preferences")
          }
          Button("清空 UserDefaults") {
            UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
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
