import AppKit
import Logging
import SwiftData
import SwiftUI

public struct DatabaseWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var clipRecords: [ClipRecord]
  @Query(sort: \ClipFolderRecord.createdAt, order: .reverse)
  private var clipFolders: [ClipFolderRecord]
  @Query(sort: \FileRecord.createdAt, order: .reverse)
  private var fileRecords: [FileRecord]

  private let logger = Logger(label: "com.getclipo.database-window")

  private enum DBTable: String, CaseIterable, Identifiable {
    case clipRecord = "ClipRecord"
    case clipFolderRecord = "ClipFolderRecord"
    case fileRecord = "FileRecord"

    var id: String { rawValue }
    var title: String {
      switch self {
      case .clipRecord: return "ClipRecord"
      case .clipFolderRecord: return "ClipFolderRecord"
      case .fileRecord: return "FileRecord"
      }
    }
  }

  @State private var selectedTable: DBTable = .clipRecord

  public init() {}

  public var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      // 顶部工具栏：表选择 + 计数
      HStack(spacing: 12) {
        Picker("表", selection: $selectedTable) {
          ForEach(DBTable.allCases) { table in
            Text(table.title).tag(table)
          }
        }
        .pickerStyle(.segmented)

        Spacer()
        Text("共 \(currentCount) 条")
          .font(.caption)
          .foregroundColor(.secondary)
      }

      Divider()

      Group {
        switch selectedTable {
        case .clipRecord:
          recordsTable
        case .clipFolderRecord:
          foldersTable
        case .fileRecord:
          filesTable
        }
      }
    }
    .padding(16)
    .frame(minWidth: 800, minHeight: 600)
    .onAppear {
      logger.info("📚 打开数据库查看窗口")
    }
  }

  private var recordsTable: some View {
    Table(clipRecords) {
      TableColumn("类型") { item in
        Text(item.type.rawValue)
      }

      TableColumn("内容") { item in
        Text(summary(for: item))
          .lineLimit(1)
      }

      TableColumn("颜色") { item in
        if let colorString = item.color, let color = ColorUtils.rgbStringToColor(colorString) {
          HStack {
            Circle()
              .fill(color)
              .frame(width: 14, height: 14)
            Text(colorString)
          }
        } else {
          Text("-")
            .foregroundColor(.secondary)
        }
      }

      TableColumn("来源") { item in
        Text("\(item.sourceApp ?? "-") (\(item.sourceAppBundleId ?? "-"))")
          .lineLimit(1)
      }

      TableColumn("文件夹") { item in
        Text(item.folder?.name ?? "-")
      }

      TableColumn("创建时间") { item in
        Text(format(date: item.createdAt))
      }

      TableColumn("最近粘贴") { item in
        Text(format(date: item.lastPasteAt))
      }

      TableColumn("粘贴次数") { item in
        Text(String(item.pasteCount))
      }
    }
  }

  private var foldersTable: some View {
    Table(clipFolders) {
      TableColumn("名称") { folder in
        Text(folder.name)
      }

      TableColumn("创建时间") { folder in
        Text(format(date: folder.createdAt))
      }

      TableColumn("ID") { folder in
        Text(folder.id.uuidString)
          .lineLimit(1)
      }
    }
  }

  private var filesTable: some View {
    Table(fileRecords) {
      TableColumn("路径") { file in
        Text(file.path)
      }

      TableColumn("大小") { file in
        Text(DataSizeUtils.formatBytesToReadableSize(file.size))
      }

      TableColumn("创建时间") { file in
        Text(format(date: file.createdAt))
      }
    }
  }

  private func format(date: Date) -> String {
    date.formatted(date: .abbreviated, time: .shortened)
  }

  private var currentCount: Int {
    switch selectedTable {
    case .clipRecord: return clipRecords.count
    case .clipFolderRecord: return clipFolders.count
    case .fileRecord: return fileRecords.count
    }
  }

  private func summary(for item: ClipRecord) -> String {
    switch item.type {
    case .text:
      return item.textContent?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)
        .description
        ?? "(空文本)"
    case .image:
      let widthText = item.imageWidth.map(String.init) ?? "?"
      let heightText = item.imageHeight.map(String.init) ?? "?"
      return "图片 \(widthText)x\(heightText)"
    case .files:
      let count = item.files?.count ?? 0
      return "文件 \(count) 个"
    case .richText:
      return "富文本"
    case .color:
      return item.color ?? "颜色"
    case .link:
      return "链接"
    }
  }
}
