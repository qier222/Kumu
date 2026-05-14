import AppKit
import ImageIO
import Logging
import SwiftData

actor ClipRecordStorageService {
  private struct FileMetadataInput: Sendable {
    let id: UUID
    let path: String
    let isDirectory: Bool
    let securityScopedBookmarkData: Data?
  }

  private let modelContainer: ModelContainer
  private let logger = Logger(label: Constants.loggerLabel("clip-record-storage-service"))

  init(modelContainer: ModelContainer) {
    self.modelContainer = modelContainer
  }

  func addText(
    source: ClipRecordSource,
    text: String,
    hiddenInHistory: Bool = false
  ) async -> UUID? {
    logger.info("💾 开始保存文本内容")

    let record = ClipRecord(
      id: UUID(),
      type: .text,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      text: text,
      textCount: text.count,
      hiddenInHistory: hiddenInHistory,
    )

    do {
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 文本内容已保存")
      return record.id
    } catch {
      logger.error("❌ 保存文本内容失败: \(error)")
      return nil
    }
  }

  func finalizeTextRecordFromCopy(
    recordID: UUID,
    text: String,
    richText: String? = nil,
    richTextFormat: RichTextFormat? = nil
  ) async -> ClipRecordType {
    var finalContentType: ClipRecordType = .text
    let isColorUpdated = await convertRecordToColorIfNeeded(recordID: recordID, text: text)
    if isColorUpdated {
      finalContentType = .color
    }

    if finalContentType == .text {
      let isLinkUpdated = await convertRecordToLinkIfNeeded(recordID: recordID, text: text)
      if isLinkUpdated {
        finalContentType = .link
      }
    }

    if finalContentType == .text {
      let isRichTextUpdated = await convertRecordToRichTextIfNeeded(
        recordID: recordID,
        richText: richText,
        format: richTextFormat
      )
      if isRichTextUpdated {
        finalContentType = .richText
      }
    }

    return finalContentType
  }

  func addColor(
    source: ClipRecordSource,
    text: String,
    color: String,
    colorFormat: ColorFormat = .hex
  ) async -> UUID? {
    logger.info("💾 开始保存颜色内容")

    let record = ClipRecord(
      id: UUID(),
      type: .color,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      text: text,
      textCount: text.count,
      color: color,
      colorFormat: colorFormat
    )

    do {
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 颜色内容已保存: \(text)")
      return record.id
    } catch {
      logger.error("❌ 保存颜色内容失败: \(error)")
      return nil
    }
  }

  func addImage(source: ClipRecordSource, imageInput: ImageInput) async -> UUID? {
    var image: NSImage
    var imageFileAccess: ClipRecordFileAccess.ScopedURL?
    var imageSecurityScopedBookmarkData: Data?
    defer { imageFileAccess?.stopAccessing() }

    switch imageInput {
    case .imageData(let imageData):
      guard let imageFromData = NSImage(data: imageData) else {
        logger.error("❌ 无法从图片数据创建 NSImage 对象")
        return nil
      }
      image = imageFromData
    case .filePath(let imageFilePath):
      let imageURL = FileUtils.normalizedFileURL(fromPath: imageFilePath)
      imageSecurityScopedBookmarkData = ClipRecordFileAccess.makeBookmarkData(
        for: imageURL,
        purpose: "save-image-record"
      )
      imageFileAccess = ClipRecordFileAccess.scopedURL(
        path: imageURL.path,
        bookmarkData: imageSecurityScopedBookmarkData,
        purpose: "save-image-record"
      )

      guard
        let imageFromFilePath = NSImage(contentsOfFile: imageFileAccess?.url.path ?? imageURL.path)
      else {
        logger.error(
          "❌ 无法从文件路径获取图片: \(imageURL.path), hasBookmark=\(imageSecurityScopedBookmarkData != nil), usedBookmark=\(imageFileAccess?.usedBookmark ?? false), securityScoped=\(imageFileAccess?.isAccessingSecurityScopedResource ?? false)"
        )
        return nil
      }
      image = imageFromFilePath
    }

    let id = UUID()
    let imageFormat = imageInput.imageFormat
    let imageThumbnail: Data?
    switch imageInput {
    case .imageData:
      imageThumbnail = generateThumbnailData(from: imageInput) ?? generateThumbnailData(from: image)
    case .filePath:
      imageThumbnail =
        imageFileAccess.flatMap { generateThumbnailData(from: $0.url) }
        ?? generateThumbnailData(from: image)
    }

    let imageFilePath: String?
    switch imageInput {
    case .imageData(let imageData):
      imageFilePath =
        ImageFileStorage.shared.saveImageData(imageData, id: id, imageFormat: imageFormat)
        ?? ImageFileStorage.shared.saveImage(image, id: id)
    case .filePath(let sourceFilePath):
      imageFilePath =
        imageFileAccess?.url.path ?? FileUtils.normalizedFileURL(fromPath: sourceFilePath).path
    }
    logger.info(
      "🖼️ 图片文件路径: \(imageFilePath ?? "nil"), hasBookmark=\(imageSecurityScopedBookmarkData != nil)"
    )

    let record = ClipRecord(
      id: id,
      type: .image,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      imageThumbnail: imageThumbnail,
      imageHeight: Int(image.size.height),
      imageWidth: Int(image.size.width),
      imageFilePath: imageFilePath,
      imageFormat: imageFormat,
      imageSecurityScopedBookmarkData: imageSecurityScopedBookmarkData,
    )

    do {
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 图片内容已保存")
      return record.id
    } catch {
      logger.error("❌ 保存图片内容失败: \(error)")
      return nil
    }
  }

  func addFiles(source: ClipRecordSource, files: [URL]) async -> UUID? {
    let fileRecords = files.map { file in
      let normalizedURL = FileUtils.normalizedFileURL(fromPath: file.path())
      let normalized = normalizedURL.path
      let bookmarkData = ClipRecordFileAccess.makeBookmarkData(
        for: normalizedURL,
        purpose: "save-file-record"
      )

      let isDir: Bool
      do {
        let resourceValues = try URL(fileURLWithPath: normalized).resourceValues(forKeys: [
          .isDirectoryKey
        ])
        isDir = resourceValues.isDirectory ?? false
      } catch {
        isDir = false
      }

      return FileRecord(
        id: UUID(),
        path: normalized,
        size: 0,
        createdAt: .now,
        isDirectory: isDir,
        securityScopedBookmarkData: bookmarkData
      )
    }

    let recordType: ClipRecordType =
      fileRecords.count == 1
        && !fileRecords[0].isDirectory
        && VideoThumbnailGenerator.canGenerateThumbnail(
          for: FileUtils.normalizedFileURL(fromPath: fileRecords[0].path)
        )
      ? .video
      : .files

    let record = ClipRecord(
      id: UUID(),
      type: recordType,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      files: fileRecords
    )

    do {
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 文件内容已保存")
    } catch {
      logger.error("❌ 保存文件内容失败: \(error)")
      return nil
    }

    let inputs = fileRecords.map {
      FileMetadataInput(
        id: $0.id,
        path: $0.path,
        isDirectory: $0.isDirectory,
        securityScopedBookmarkData: $0.securityScopedBookmarkData
      )
    }
    updateFileSize(recordId: record.id, files: inputs)
    updateVideoThumbnails(recordId: record.id, files: inputs)
    return record.id
  }

  @discardableResult
  func deleteRecord(id: UUID, mode: ClipRecordDeleteMode) async -> Bool {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let item = try fetchRecord(id: id, in: modelContext) else {
        return false
      }

      if mode == .history, item.space != nil {
        try modelContext.transaction {
          item.hiddenInHistory = true
        }
        logger.info("🗑️ 剪贴板项目已从历史记录隐藏")
        return true
      }

      if mode == .removeFromSpace {
        try modelContext.transaction {
          item.space = nil
        }
        logger.info("🗑️ 剪贴板项目已从空间移除")
        return true
      }

      let deletedRecordID = item.id
      try modelContext.transaction {
        modelContext.delete(item)
      }

      LinkFaviconFileStorage.shared.deleteFavicon(for: deletedRecordID)
      logger.info("🗑️ 剪贴板项目已删除")
      return true
    } catch {
      logger.error("❌ 删除剪贴板项目失败: \(error)")
      return false
    }
  }

  func updateRecordToColor(id: UUID, color: String) async -> Bool {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: id, in: modelContext) else {
        logger.error("❌ 更新颜色失败，找不到记录: \(id.uuidString)")
        return false
      }
      try modelContext.transaction {
        record.type = .color
        record.color = color
      }
      logger.info("✅ 更新颜色成功: \(color)")
      return true
    } catch {
      logger.error("❌ 更新颜色失败: \(error)")
      return false
    }
  }

  func updateRecordToLink(id: UUID, metadata: LinkMetadataUpdate) async -> Bool {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: id, in: modelContext) else {
        logger.error("❌ 更新链接失败，找不到记录: \(id.uuidString)")
        return false
      }

      let faviconFilePath = saveLinkFavicon(data: metadata.favicon, recordID: id)
      try modelContext.transaction {
        record.type = .link
        record.linkTitle = metadata.title
        record.linkImage = metadata.image
        record.linkFavicon = nil
        record.linkFaviconFilePath = faviconFilePath
      }

      if faviconFilePath == nil {
        LinkFaviconFileStorage.shared.deleteFavicon(for: id)
      }

      logger.info("✅ 更新链接成功: \(id.uuidString)")
      return true
    } catch {
      logger.error("❌ 更新链接失败: \(error)")
      return false
    }
  }

  func updateRecordToRichText(id: UUID, richText: String, format: RichTextFormat) async -> Bool {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: id, in: modelContext) else {
        logger.error("❌ 更新富文本失败，找不到记录: \(id.uuidString)")
        return false
      }
      try modelContext.transaction {
        record.type = .richText
        record.richText = richText
        record.richTextFormat = format
      }
      logger.info("✅ 更新富文本成功")
      return true
    } catch {
      logger.error("❌ 更新富文本失败: \(error)")
      return false
    }
  }

  func incrementPasteStats(recordID: UUID) async {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: recordID, in: modelContext) else {
        logger.error("❌ 更新粘贴统计失败，找不到记录: \(recordID.uuidString)")
        return
      }
      try modelContext.transaction {
        record.lastPasteAt = .now
        record.pasteCount += 1
      }
      logger.info("🧾 已更新粘贴统计: \(recordID.uuidString)")
    } catch {
      logger.error("❌ 更新粘贴统计失败: \(error)")
    }
  }

  func clear() async {
    do {
      let modelContext = ModelContext(modelContainer)
      let items = try modelContext.fetch(FetchDescriptor<ClipRecord>())
      let deletedRecordIDs = items.map(\.id)

      try modelContext.transaction {
        for item in items {
          modelContext.delete(item)
        }
      }

      for recordID in deletedRecordIDs {
        LinkFaviconFileStorage.shared.deleteFavicon(for: recordID)
      }
    } catch {
      logger.error("❌ 清空剪贴板历史记录失败: \(error)")
    }
  }

  func eraseHistory() async {
    do {
      let modelContext = ModelContext(modelContainer)
      let items = try modelContext.fetch(FetchDescriptor<ClipRecord>())
      let deletedRecordIDs = try eraseHistoryItems(items, in: modelContext)

      for recordID in deletedRecordIDs {
        LinkFaviconFileStorage.shared.deleteFavicon(for: recordID)
      }
      logger.info("✅ 剪贴板历史记录已清空")
    } catch {
      logger.error("❌ 清空剪贴板历史记录失败: \(error)")
    }
  }

  func eraseHistory(before cutoffDate: Date) async {
    do {
      let modelContext = ModelContext(modelContainer)
      let descriptor = FetchDescriptor<ClipRecord>(
        predicate: #Predicate { record in
          record.createdAt < cutoffDate && (record.hiddenInHistory ?? false) == false
        }
      )
      let items = try modelContext.fetch(descriptor)
      let deletedRecordIDs = try eraseHistoryItems(items, in: modelContext)

      for recordID in deletedRecordIDs {
        LinkFaviconFileStorage.shared.deleteFavicon(for: recordID)
      }

      if !items.isEmpty {
        logger.info("✅ 已清理过期剪贴板历史记录: \(items.count)")
      }
    } catch {
      logger.error("❌ 清理过期剪贴板历史记录失败: \(error)")
    }
  }

  private func eraseHistoryItems(
    _ items: [ClipRecord],
    in modelContext: ModelContext
  ) throws -> [UUID] {
    let deletedRecordIDs = items.compactMap { item in
      item.space == nil ? item.id : nil
    }

    try modelContext.transaction {
      for item in items {
        if item.space == nil {
          modelContext.delete(item)
        } else {
          item.hiddenInHistory = true
        }
      }
    }

    return deletedRecordIDs
  }

  private func updateFileSize(recordId: UUID, files: [FileMetadataInput]) {
    Task.detached { [weak self] in
      guard let self = self else { return }

      let results: [(UUID, Int64)] = await withTaskGroup(of: (UUID, Int64).self) { group in
        for file in files {
          group.addTask {
            let access = ClipRecordFileAccess.scopedURL(
              path: file.path,
              bookmarkData: file.securityScopedBookmarkData,
              purpose: "file-size"
            )
            defer { access.stopAccessing() }

            let url = access.url
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)

            let size: Int64
            if exists {
              if isDirectory.boolValue {
                size = (try? FileUtils.directorySize(at: url)) ?? 0
              } else {
                size = (try? FileUtils.fileSizeBytes(at: url)) ?? 0
              }
            } else {
              size = 0
            }
            return (file.id, size)
          }
        }

        var collected: [(UUID, Int64)] = []
        for await result in group {
          collected.append(result)
        }
        return collected
      }

      let sizesById = Dictionary(uniqueKeysWithValues: results)
      await self.applyFileSizes(recordId: recordId, sizesById: sizesById)
    }
  }

  private func updateVideoThumbnails(recordId: UUID, files: [FileMetadataInput]) {
    guard let file = files.first, files.count == 1, !file.isDirectory else {
      return
    }

    let videoAccess = ClipRecordFileAccess.scopedURL(
      path: file.path,
      bookmarkData: file.securityScopedBookmarkData,
      purpose: "video-thumbnail-type-check"
    )
    let videoURL = videoAccess.url
    guard VideoThumbnailGenerator.canGenerateThumbnail(for: videoURL) else {
      videoAccess.stopAccessing()
      return
    }
    videoAccess.stopAccessing()

    Task.detached(priority: .utility) { [weak self] in
      guard let self = self else { return }
      let access = ClipRecordFileAccess.scopedURL(
        path: file.path,
        bookmarkData: file.securityScopedBookmarkData,
        purpose: "video-thumbnail"
      )
      defer { access.stopAccessing() }

      let url = access.url
      guard FileUtils.fileExists(at: url) else {
        await self.applyVideoThumbnail(recordId: recordId, fileID: file.id, thumbnail: nil)
        return
      }

      let startTime = Date()
      self.logger.info("🎬 开始提取视频封面: \(url.lastPathComponent)")
      let thumbnailResult = await VideoThumbnailGenerator.makeThumbnail(for: url)
      let elapsedSeconds = Date().timeIntervalSince(startTime)
      let formattedElapsedSeconds = String(format: "%.3f", elapsedSeconds)
      let result =
        thumbnailResult.data == nil && !thumbnailResult.metadata.hasDisplayValue ? "失败" : "成功"
      self.logger.info(
        "🎬 结束提取视频封面: \(url.lastPathComponent)，结果: \(result)，耗时: \(formattedElapsedSeconds) 秒")

      await self.applyVideoThumbnail(
        recordId: recordId,
        fileID: file.id,
        thumbnail: thumbnailResult.data,
        metadata: thumbnailResult.metadata
      )
    }
  }

  private func applyFileSizes(recordId: UUID, sizesById: [UUID: Int64]) async {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: recordId, in: modelContext) else {
        return
      }
      try modelContext.transaction {
        guard let files = record.files else { return }
        for file in files {
          if let newSize = sizesById[file.id] {
            file.size = newSize
          }
        }
      }
      logger.info("✅ 已更新文件大小（\(sizesById.count) 个）")
    } catch {
      logger.error("❌ 更新文件大小失败: \(error)")
    }
  }

  private func applyVideoThumbnail(
    recordId: UUID,
    fileID: UUID,
    thumbnail: Data?,
    metadata: VideoFileMetadata? = nil
  ) async {
    guard thumbnail != nil || metadata != nil else {
      return
    }

    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: recordId, in: modelContext) else {
        return
      }
      try modelContext.transaction {
        guard let files = record.files else { return }
        for file in files {
          if file.id == fileID {
            if let thumbnail {
              file.videoThumbnail = thumbnail
            }
            if let metadata {
              file.videoMetadata = metadata.encoded
            }
          }
        }
      }
      await MainActor.run {
        let message = Notifications.VideoThumbnailUpdated(
          recordID: recordId,
          fileID: fileID,
          thumbnail: thumbnail,
          videoMetadata: metadata?.encoded
        )
        NotificationCenter.default.post(message, subject: nil)
      }
    } catch {
      logger.error("❌ 更新视频封面失败: \(error)")
    }
  }

  private func fetchRecord(id: UUID, in modelContext: ModelContext) throws -> ClipRecord? {
    let descriptor = FetchDescriptor<ClipRecord>(
      predicate: #Predicate { $0.id == id }
    )
    return try modelContext.fetch(descriptor).first
  }

  private func generateThumbnailData(from: NSImage) -> Data? {
    var rect = CGRect(origin: .zero, size: from.size)
    guard let image = from.cgImage(forProposedRect: &rect, context: nil, hints: nil),
      let data = ThumbnailDataFactory.imageCardData(from: image)
    else {
      logger.error("❌ 缩略图无法生成图片卡片数据")
      return nil
    }

    return data
  }

  private func generateThumbnailData(from imageInput: ImageInput) -> Data? {
    switch imageInput {
    case .imageData(let imageData):
      guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else {
        logger.error("❌ 图片数据无法创建 ImageIO 数据源")
        return nil
      }
      return generateThumbnailData(from: source)
    case .filePath(let imageFilePath):
      return generateThumbnailData(from: FileUtils.normalizedFileURL(fromPath: imageFilePath))
    }
  }

  private func generateThumbnailData(from imageURL: URL) -> Data? {
    guard let source = CGImageSourceCreateWithURL(imageURL as CFURL, nil) else {
      logger.error("❌ 图片文件无法创建 ImageIO 数据源: \(imageURL.path)")
      return nil
    }
    return generateThumbnailData(from: source)
  }

  private func generateThumbnailData(from source: CGImageSource) -> Data? {
    guard let data = ThumbnailDataFactory.imageCardData(from: source) else {
      logger.error("❌ ImageIO 无法生成图片卡片缩略图")
      return nil
    }

    return data
  }

  private func saveLinkFavicon(data: Data?, recordID: UUID) -> String? {
    guard let data else {
      return nil
    }

    guard let image = NSImage(data: data) else {
      logger.warning("⚠️ favicon 数据无法解码为 NSImage: \(recordID.uuidString)")
      return nil
    }

    let savedPath = LinkFaviconFileStorage.shared.saveFavicon(image, for: recordID)
    if savedPath == nil {
      logger.warning("⚠️ favicon 本地落盘失败: \(recordID.uuidString)")
    }
    return savedPath
  }

  private func convertRecordToColorIfNeeded(recordID: UUID, text: String) async -> Bool {
    let color = text.toColor()

    guard let color = color else {
      return false
    }

    let colorString = color.toRGBAString()
    return await updateRecordToColor(id: recordID, color: colorString)
  }

  private func convertRecordToLinkIfNeeded(recordID: UUID, text: String) async -> Bool {
    let url = URL(string: text)

    guard let url = url else {
      return false
    }

    guard url.scheme == "http" || url.scheme == "https" else {
      return false
    }

    let meta: WebpageMetadata?
    if MetadataSpider.shouldUseURLSession(url.absoluteString) {
      meta = await MetadataSpider.getWebpageMetaViaURLSession(url: url.absoluteString)
    } else {
      meta = await MetadataSpiderWebView.getWebpageMetaViaWebview(
        url: url.absoluteString, timeout: 10)
    }
    logger.info("🌐 获取到 meta 信息: \(String(describing: meta))")

    let metadata = LinkMetadataUpdate(
      title: meta?.title,
      image: resizeOGImage(meta?.image),
      favicon: meta?.favicon
    )
    let updated = await updateRecordToLink(id: recordID, metadata: metadata)
    if updated {
      logger.info("✅ 更新链接成功: \(url.absoluteString)")
    }
    return updated
  }

  private func convertRecordToRichTextIfNeeded(
    recordID: UUID,
    richText: String?,
    format: RichTextFormat?
  ) async -> Bool {
    guard let richText = richText, let format = format else {
      logger.info("⚠️ 没有找到富文本数据")
      return false
    }

    return await updateRecordToRichText(
      id: recordID,
      richText: richText,
      format: format
    )
  }

  private func resizeOGImage(_ imageData: Data?) -> Data? {
    guard let imageData else {
      return nil
    }

    return ThumbnailDataFactory.linkPreviewData(from: imageData)
  }
}

struct ClipRecordSource: Sendable {
  let name: String
  let bundleId: String

  static let kumu = ClipRecordSource(
    name: Constants.appName,
    bundleId: Constants.bundleIdentifier
  )

  static let safari = ClipRecordSource(
    name: "Safari",
    bundleId: "com.apple.Safari"
  )

  static let textEdit = ClipRecordSource(
    name: "文本编辑",
    bundleId: "com.apple.TextEdit"
  )

  static let terminal = ClipRecordSource(
    name: "终端",
    bundleId: "com.apple.Terminal"
  )

  static let universalClipboard = ClipRecordSource(
    name: Constants.universalClipboardSourceName,
    bundleId: Constants.universalClipboardBundleIdentifier
  )
}

enum ImageInput: Sendable {
  case imageData(Data)
  case filePath(String)

  var imageFormat: ImageFormat? {
    switch self {
    case .imageData(let imageData):
      return ImageFormat(imageData: imageData)
    case .filePath(let imageFilePath):
      return ImageFormat(fileExtension: URL(fileURLWithPath: imageFilePath).pathExtension)
    }
  }
}

struct LinkMetadataUpdate: Sendable {
  let title: String?
  let image: Data?
  let favicon: Data?
}

enum ClipRecordDeleteMode: Sendable {
  case permanent
  case history
  case removeFromSpace
}
