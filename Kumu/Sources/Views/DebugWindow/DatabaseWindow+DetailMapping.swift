import SwiftUI

extension DatabaseWindow {
  // MARK: - 当前选中项与详情映射

  var selectedClipRecord: ClipRecord? {
    clipRecords.first { selectedClipRecordIDs.contains($0.id) }
  }

  var selectedClipFolder: ClipSpace? {
    clipFolders.first { selectedClipFolderIDs.contains($0.id) }
  }

  var selectedFileRecord: FileRecord? {
    fileRecords.first { selectedFileRecordIDs.contains($0.id) }
  }

  var selectedUsageEvent: UsageEvent? {
    usageEvents.first { selectedUsageEventIDs.contains($0.id) }
  }

  var detailTitle: String {
    switch selectedTable {
    case .clipRecord:
      return "ClipRecord 详情"
    case .clipSpace:
      return "ClipSpace 详情"
    case .fileRecord:
      return "FileRecord 详情"
    case .usageEvent:
      return "UsageEvent 详情"
    }
  }

  var detailItems: [KeyValueItem] {
    switch selectedTable {
    case .clipRecord:
      guard let r = selectedClipRecord else { return [] }
      return makeItems(for: r)
    case .clipSpace:
      guard let f = selectedClipFolder else { return [] }
      return makeItems(for: f)
    case .fileRecord:
      guard let f = selectedFileRecord else { return [] }
      return makeItems(for: f)
    case .usageEvent:
      guard let event = selectedUsageEvent else { return [] }
      return makeItems(for: event)
    }
  }

  func makeItems(for record: ClipRecord) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    items.append(contentsOf: baseItems(for: record))
    items.append(contentsOf: sourceItems(for: record))
    items.append(contentsOf: textItems(for: record))
    items.append(contentsOf: imageItems(for: record))
    items.append(contentsOf: filesItems(for: record))
    items.append(contentsOf: richTextItems(for: record))
    items.append(contentsOf: colorItems(for: record))
    items.append(contentsOf: linkItems(for: record))
    return items
  }

  func baseItems(for record: ClipRecord) -> [KeyValueItem] {
    [
      .init(key: "id", value: describe(record.id)),
      .init(key: "type", value: record.type.rawValue),
      .init(key: "createdAt", value: format(date: record.createdAt)),
      .init(key: "lastPasteAt", value: format(date: record.lastPasteAt)),
      .init(key: "pasteCount", value: String(record.pasteCount)),
      .init(key: "space", value: record.space?.name ?? "-"),
    ]
  }

  func sourceItems(for record: ClipRecord) -> [KeyValueItem] {
    [
      .init(key: "sourceApp", value: record.sourceApp ?? "-"),
      .init(key: "sourceAppBundleId", value: record.sourceAppBundleId ?? "-"),
    ]
  }

  func textItems(for record: ClipRecord) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    if let text = record.text { items.append(.init(key: "text", value: text)) }
    if let textCount = record.textCount {
      items.append(.init(key: "textCount", value: String(textCount)))
    }
    return items
  }

  func imageItems(for record: ClipRecord) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    if let w = record.imageWidth { items.append(.init(key: "imageWidth", value: String(w))) }
    if let h = record.imageHeight { items.append(.init(key: "imageHeight", value: String(h))) }
    if let path = record.imageFilePath { items.append(.init(key: "imageFilePath", value: path)) }
    if let format = record.imageFormat {
      items.append(.init(key: "imageFormat", value: format.rawValue))
    }
    items.append(
      .init(
        key: "imageSecurityScopedBookmarkData",
        value: record.imageSecurityScopedBookmarkData.map { "<Data \($0.count) bytes>" } ?? "-"
      )
    )
    if let thumb = record.imageThumbnail {
      items.append(.init(key: "imageThumbnail", value: "<Data \(thumb.count) bytes>"))
    }
    return items
  }

  func filesItems(for record: ClipRecord) -> [KeyValueItem] {
    guard let files = record.files, !files.isEmpty else { return [] }
    var items: [KeyValueItem] = []
    items.append(.init(key: "files.count", value: String(files.count)))
    let paths = files.map { $0.path }.joined(separator: "\n")
    items.append(.init(key: "files.paths", value: paths))
    return items
  }

  func richTextItems(for record: ClipRecord) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    if let rich = record.richText { items.append(.init(key: "richText", value: rich)) }
    if let fmt = record.richTextFormat {
      items.append(.init(key: "richTextFormat", value: fmt.rawValue))
    }
    return items
  }

  func colorItems(for record: ClipRecord) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    if let color = record.color { items.append(.init(key: "color", value: color)) }
    if let fmt = record.colorFormat { items.append(.init(key: "colorFormat", value: fmt.rawValue)) }
    return items
  }

  func linkItems(for record: ClipRecord) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    if let title = record.linkTitle { items.append(.init(key: "linkTitle", value: title)) }
    if let img = record.linkImage {
      items.append(.init(key: "linkImage", value: "<Data \(img.count) bytes>"))
    }
    if let favicon = record.linkFavicon {
      items.append(.init(key: "linkFavicon", value: "<Data \(favicon.count) bytes>"))
    }
    if let path = record.linkFaviconFilePath {
      items.append(.init(key: "linkFaviconFilePath", value: path))
    }
    return items
  }

  func makeItems(for folder: ClipSpace) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    items.append(.init(key: "id", value: describe(folder.id)))
    items.append(.init(key: "name", value: folder.name))
    items.append(.init(key: "createdAt", value: format(date: folder.createdAt)))
    return items
  }

  func makeItems(for file: FileRecord) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    items.append(.init(key: "id", value: describe(file.id)))
    items.append(.init(key: "path", value: file.path))
    items.append(
      .init(
        key: "securityScopedBookmarkData",
        value: file.securityScopedBookmarkData.map { "<Data \($0.count) bytes>" } ?? "-"
      )
    )
    items.append(.init(key: "size", value: DataSizeUtils.formatBytesToReadableSize(file.size)))
    items.append(.init(key: "size.bytes", value: String(file.size)))
    items.append(.init(key: "videoMetadata", value: file.videoMetadata ?? "-"))
    items.append(.init(key: "createdAt", value: format(date: file.createdAt)))
    return items
  }

  func makeItems(for event: UsageEvent) -> [KeyValueItem] {
    var items: [KeyValueItem] = []
    items.append(.init(key: "id", value: describe(event.id)))
    items.append(.init(key: "type", value: event.type.rawValue))
    items.append(.init(key: "timestamp", value: format(date: event.timestamp)))
    items.append(.init(key: "year", value: String(event.year)))
    items.append(.init(key: "month", value: String(event.month)))
    items.append(.init(key: "day", value: String(event.day)))
    items.append(.init(key: "hour", value: String(event.hour)))
    items.append(.init(key: "dayKey", value: event.dayKey))
    items.append(.init(key: "recordID", value: event.recordID.map(describe) ?? "-"))
    items.append(.init(key: "contentType", value: event.contentType?.rawValue ?? "-"))
    items.append(.init(key: "sourceApp", value: event.sourceApp ?? "-"))
    items.append(.init(key: "sourceAppBundleId", value: event.sourceAppBundleId ?? "-"))
    items.append(.init(key: "targetApp", value: event.targetApp ?? "-"))
    items.append(.init(key: "targetAppBundleId", value: event.targetAppBundleId ?? "-"))
    return items
  }

  func describe(_ id: some CustomStringConvertible) -> String { String(describing: id) }

  func format(date: Date) -> String {
    date.formatted(date: .abbreviated, time: .shortened)
  }
}
