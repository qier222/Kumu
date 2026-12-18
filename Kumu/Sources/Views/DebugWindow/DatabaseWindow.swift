import AppKit
import Logging
import SwiftData
import SwiftUI

public struct DatabaseWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  var clipRecords: [ClipRecord]
  @Query(
    sort: [
      SortDescriptor(\ClipSpace.sortOrder, order: .reverse),
      SortDescriptor(\ClipSpace.createdAt, order: .reverse),
    ]
  )
  var clipFolders: [ClipSpace]
  @Query(sort: \FileRecord.createdAt, order: .reverse)
  var fileRecords: [FileRecord]
  @Query(sort: \UsageEvent.timestamp, order: .reverse)
  var usageEvents: [UsageEvent]

  private let logger = Logger(label: Constants.loggerLabel("database-window"))

  enum DBTable: String, CaseIterable, Identifiable {
    case clipRecord = "ClipRecord"
    case clipSpace = "ClipSpace"
    case fileRecord = "FileRecord"
    case usageEvent = "UsageEvent"

    var id: String { rawValue }
    var title: String {
      switch self {
      case .clipRecord: return "ClipRecord"
      case .clipSpace: return "ClipSpace"
      case .fileRecord: return "FileRecord"
      case .usageEvent: return "UsageEvent"
      }
    }
  }

  @State var selectedTable: DBTable = .clipRecord
  @State var selectedClipRecordIDs: Set<ClipRecord.ID> = []
  @State var selectedClipFolderIDs: Set<ClipSpace.ID> = []
  @State var selectedFileRecordIDs: Set<FileRecord.ID> = []
  @State var selectedUsageEventIDs: Set<UsageEvent.ID> = []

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

      HStack(spacing: 12) {
        Group {
          switch selectedTable {
          case .clipRecord:
            recordsTable
          case .clipSpace:
            foldersTable
          case .fileRecord:
            filesTable
          case .usageEvent:
            usageEventsTable
          }
        }
        .frame(minWidth: 500)

        Divider()

        KeyValueDetailView(title: detailTitle, items: detailItems)
          .frame(minWidth: 320)
      }
    }
    .padding(16)
    .frame(minWidth: 800, minHeight: 600)
    .onAppear {
      logger.info("📚 打开数据库查看窗口")
    }
    .onChange(of: selectedTable) {
      // 切换表时清空选择
      selectedClipRecordIDs.removeAll()
      selectedClipFolderIDs.removeAll()
      selectedFileRecordIDs.removeAll()
      selectedUsageEventIDs.removeAll()
    }
  }

  private var recordsTable: some View {
    Table(clipRecords, selection: $selectedClipRecordIDs) {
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

      TableColumn("空间") { item in
        Text(item.space?.name ?? "-")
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
    Table(clipFolders, selection: $selectedClipFolderIDs) {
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
    Table(fileRecords, selection: $selectedFileRecordIDs) {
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

  private var usageEventsTable: some View {
    Table(usageEvents, selection: $selectedUsageEventIDs) {
      TableColumn("事件") { event in
        Text(event.type.rawValue)
      }

      TableColumn("时间") { event in
        Text(format(date: event.timestamp))
      }

      TableColumn("内容类型") { event in
        Text(event.contentType?.rawValue ?? "-")
      }

      TableColumn("来源应用") { event in
        Text(displayApp(name: event.sourceApp, bundleId: event.sourceAppBundleId))
          .lineLimit(1)
      }

      TableColumn("目标应用") { event in
        Text(displayApp(name: event.targetApp, bundleId: event.targetAppBundleId))
          .lineLimit(1)
      }

      TableColumn("日期") { event in
        Text(event.dayKey)
      }
    }
  }

  private var currentCount: Int {
    switch selectedTable {
    case .clipRecord: return clipRecords.count
    case .clipSpace: return clipFolders.count
    case .fileRecord: return fileRecords.count
    case .usageEvent: return usageEvents.count
    }
  }

  private func displayApp(name: String?, bundleId: String?) -> String {
    let resolvedName = name?.isEmpty == false ? name! : "-"
    let resolvedBundleId = bundleId?.isEmpty == false ? bundleId! : "-"
    return "\(resolvedName) (\(resolvedBundleId))"
  }

  private func summary(for item: ClipRecord) -> String {
    switch item.type {
    case .text:
      return item.text?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80)
        .description
        ?? "(空文本)"
    case .image:
      let widthText = item.imageWidth.map(String.init) ?? "?"
      let heightText = item.imageHeight.map(String.init) ?? "?"
      return "图片 \(widthText)x\(heightText)"
    case .files:
      let count = item.files?.count ?? 0
      return "文件 \(count) 个"
    case .video:
      return "视频"
    case .richText:
      return item.richText ?? "-"
    case .color:
      return item.color ?? "颜色"
    case .link:
      return "链接"
    }
  }

  // 详情映射扩展见 `DatabaseWindow+DetailMapping.swift`
}
