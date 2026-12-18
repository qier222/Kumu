import AppKit
import ImageIO
import Logging
import SwiftData

private actor ClipRecordBackgroundWorkLimiter {
  private var availablePermits: Int
  private var waiters: [CheckedContinuation<Void, Never>] = []

  init(maxConcurrentWorkItems: Int) {
    availablePermits = max(maxConcurrentWorkItems, 1)
  }

  func acquire() async {
    if availablePermits > 0 {
      availablePermits -= 1
      return
    }

    await withCheckedContinuation { continuation in
      waiters.append(continuation)
    }
  }

  func release() {
    if waiters.isEmpty {
      availablePermits += 1
    } else {
      waiters.removeFirst().resume()
    }
  }
}

actor ClipRecordStorageService {
  struct CapturedTextInsertResult: Sendable {
    let recordID: UUID
    let contentType: ClipRecordType
  }

  private struct FileMetadataInput: Sendable {
    let id: UUID
    let path: String
    let isDirectory: Bool
  }

  private struct LinkEnrichmentInput: Sendable {
    let recordID: UUID
    let url: URL
  }

  private static let backgroundFileWorkLimiter = ClipRecordBackgroundWorkLimiter(
    maxConcurrentWorkItems: 4
  )
  private let maximumConcurrentLinkEnrichments = 3
  private var activeLinkEnrichmentCount = 0
  private var pendingLinkEnrichments: [LinkEnrichmentInput] = []

  private let modelContainer: ModelContainer
  private let imageFileStorage: ImageFileStorage
  private let linkFaviconFileStorage: LinkFaviconFileStorage
  private let logger = Logger(label: Constants.loggerLabel("clip-record-storage-service"))

  init(
    modelContainer: ModelContainer,
    imageFileStorage: ImageFileStorage = .shared,
    linkFaviconFileStorage: LinkFaviconFileStorage = .shared
  ) {
    self.modelContainer = modelContainer
    self.imageFileStorage = imageFileStorage
    self.linkFaviconFileStorage = linkFaviconFileStorage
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

  /// Stores clipboard text in its final lightweight card type in one initial transaction.
  /// Link metadata is enriched asynchronously so a Web request never delays the insert.
  func addCapturedText(
    source: ClipRecordSource,
    text: String,
    richText: String?,
    richTextFormat: RichTextFormat?
  ) async -> CapturedTextInsertResult? {
    if let color = text.toColor() {
      let colorString = color.toRGBAString()
      guard
        let recordID = await addColor(
          source: source,
          text: text,
          color: colorString,
          colorFormat: ColorUtils.inferredColorFormat(text)
        )
      else {
        return nil
      }
      return CapturedTextInsertResult(recordID: recordID, contentType: .color)
    }

    if let url = URL(string: text), url.scheme == "http" || url.scheme == "https" {
      let record = ClipRecord(
        id: UUID(),
        type: .link,
        sourceApp: source.name,
        sourceAppBundleId: source.bundleId,
        text: text,
        textCount: text.count
      )

      do {
        let modelContext = ModelContext(modelContainer)
        try modelContext.transaction {
          modelContext.insert(record)
        }
      } catch {
        logger.error("❌ 保存链接内容失败: \(error)")
        return nil
      }

      let recordID = record.id
      enqueueLinkEnrichment(LinkEnrichmentInput(recordID: recordID, url: url))
      return CapturedTextInsertResult(recordID: recordID, contentType: .link)
    }

    if let richText, let richTextFormat {
      let record = ClipRecord(
        id: UUID(),
        type: .richText,
        sourceApp: source.name,
        sourceAppBundleId: source.bundleId,
        text: text,
        textCount: text.count,
        richText: richText,
        richTextFormat: richTextFormat
      )

      do {
        let modelContext = ModelContext(modelContainer)
        try modelContext.transaction {
          modelContext.insert(record)
        }
        return CapturedTextInsertResult(recordID: record.id, contentType: .richText)
      } catch {
        logger.error("❌ 保存富文本内容失败: \(error)")
        return nil
      }
    }

    guard let recordID = await addText(source: source, text: text) else {
      return nil
    }
    return CapturedTextInsertResult(recordID: recordID, contentType: .text)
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
    colorFormat: ColorFormat? = .hex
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
    var imageFileURL: URL?
    let imageSource: CGImageSource

    switch imageInput {
    case .imageData(let imageData):
      guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else {
        logger.error("❌ 无法从图片数据创建 ImageIO 数据源")
        return nil
      }
      imageSource = source
    case .filePath(let imageFilePath):
      let imageURL = FileUtils.normalizedFileURL(fromPath: imageFilePath)
      imageFileURL = imageURL

      guard let source = CGImageSourceCreateWithURL(imageURL as CFURL, nil) else {
        logger.error("❌ 无法从图片文件创建 ImageIO 数据源: \(imageURL.path)")
        return nil
      }
      imageSource = source
    }

    guard CGImageSourceGetCount(imageSource) > 0 else {
      logger.error("❌ 图片数据源不包含可解码的图片帧")
      return nil
    }

    let id = UUID()
    let imageFormat = imageInput.imageFormat
    guard let imageThumbnail = generateThumbnailData(from: imageSource) else {
      return nil
    }

    let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any]
    let imageWidth = (properties?[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue
    let imageHeight = (properties?[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue

    let imageFilePath: String?
    switch imageInput {
    case .imageData(let imageData):
      if let savedPath = imageFileStorage.saveImageData(
        imageData,
        id: id,
        imageFormat: imageFormat
      ) {
        imageFilePath = savedPath
      } else if let fallbackImage = NSImage(data: imageData) {
        imageFilePath = imageFileStorage.saveImage(fallbackImage, id: id)
      } else {
        imageFilePath = nil
      }
    case .filePath(let sourceFilePath):
      imageFilePath =
        imageFileURL?.path ?? FileUtils.normalizedFileURL(fromPath: sourceFilePath).path
    }
    logger.info("🖼️ 图片文件路径: \(imageFilePath ?? "nil")")

    let record = ClipRecord(
      id: id,
      type: .image,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      imageThumbnail: imageThumbnail,
      imageHeight: imageHeight,
      imageWidth: imageWidth,
      imageFilePath: imageFilePath,
      imageFormat: imageFormat,
    )

    do {
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 图片内容已保存")
      return record.id
    } catch {
      if case .imageData = imageInput, let imageFilePath {
        imageFileStorage.deleteManagedImage(atPath: imageFilePath)
      }
      logger.error("❌ 保存图片内容失败: \(error)")
      return nil
    }
  }

  func addFiles(source: ClipRecordSource, files: [URL]) async -> UUID? {
    let fileRecords = files.map { file in
      let normalizedURL = FileUtils.normalizedFileURL(fromPath: file.path())
      let normalized = normalizedURL.path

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
        isDirectory: isDir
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
        isDirectory: $0.isDirectory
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

      let deletedAsset = DeletedRecordAsset(id: item.id, imageFilePath: item.imageFilePath)
      try modelContext.transaction {
        modelContext.delete(item)
      }

      cleanupDeletedRecordAssets([deletedAsset])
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
        record.bumpRenderRevision()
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
        record.bumpRenderRevision()
      }

      if faviconFilePath == nil {
        linkFaviconFileStorage.deleteFavicon(for: id)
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
        record.bumpRenderRevision()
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
      let deletedAssets = items.map {
        DeletedRecordAsset(id: $0.id, imageFilePath: $0.imageFilePath)
      }

      try modelContext.transaction {
        for item in items {
          modelContext.delete(item)
        }
      }

      cleanupDeletedRecordAssets(deletedAssets)
    } catch {
      logger.error("❌ 清空剪贴板历史记录失败: \(error)")
    }
  }

  func eraseHistory() async {
    do {
      let modelContext = ModelContext(modelContainer)
      let items = try modelContext.fetch(FetchDescriptor<ClipRecord>())
      let deletedAssets = try eraseHistoryItems(items, in: modelContext)

      cleanupDeletedRecordAssets(deletedAssets)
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
      let deletedAssets = try eraseHistoryItems(items, in: modelContext)

      cleanupDeletedRecordAssets(deletedAssets)

      if !items.isEmpty {
        logger.info("✅ 已清理过期剪贴板历史记录: \(items.count)")
      }
    } catch {
      logger.error("❌ 清理过期剪贴板历史记录失败: \(error)")
    }
  }

  private struct DeletedRecordAsset {
    let id: UUID
    let imageFilePath: String?
  }

  private func eraseHistoryItems(
    _ items: [ClipRecord],
    in modelContext: ModelContext
  ) throws -> [DeletedRecordAsset] {
    let deletedAssets = items.compactMap { item -> DeletedRecordAsset? in
      item.space == nil
        ? DeletedRecordAsset(id: item.id, imageFilePath: item.imageFilePath)
        : nil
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

    return deletedAssets
  }

  private func cleanupDeletedRecordAssets(_ deletedAssets: [DeletedRecordAsset]) {
    guard !deletedAssets.isEmpty else { return }

    let deletedIDs = Set(deletedAssets.map(\.id))
    pendingLinkEnrichments.removeAll { deletedIDs.contains($0.recordID) }

    for asset in deletedAssets {
      linkFaviconFileStorage.deleteFavicon(for: asset.id)
      if let imageFilePath = asset.imageFilePath {
        imageFileStorage.deleteManagedImage(atPath: imageFilePath)
      }
    }
  }

  private func updateFileSize(recordId: UUID, files: [FileMetadataInput]) {
    Task.detached(priority: .utility) { [weak self] in
      guard let self = self else { return }

      let results: [(UUID, Int64)] = await withTaskGroup(of: (UUID, Int64).self) { group in
        let concurrencyLimit = min(4, files.count)
        for file in files.prefix(concurrencyLimit) {
          group.addTask {
            await Self.backgroundFileWorkLimiter.acquire()
            let result = Self.loadFileSize(for: file)
            await Self.backgroundFileWorkLimiter.release()
            return result
          }
        }

        var collected: [(UUID, Int64)] = []
        var nextIndex = concurrencyLimit
        while let result = await group.next() {
          collected.append(result)
          if files.indices.contains(nextIndex) {
            let file = files[nextIndex]
            nextIndex += 1
            group.addTask {
              await Self.backgroundFileWorkLimiter.acquire()
              let result = Self.loadFileSize(for: file)
              await Self.backgroundFileWorkLimiter.release()
              return result
            }
          }
        }
        return collected
      }

      let sizesById = Dictionary(uniqueKeysWithValues: results)
      await self.applyFileSizes(recordId: recordId, sizesById: sizesById)
    }
  }

  private static func loadFileSize(for file: FileMetadataInput) -> (UUID, Int64) {
    let url = ClipRecordFileAccess.resolvedURL(path: file.path)
    var isDirectory: ObjCBool = false
    let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)

    guard exists else {
      return (file.id, 0)
    }

    let size: Int64
    if isDirectory.boolValue {
      size = (try? FileUtils.directorySize(at: url)) ?? 0
    } else {
      size = (try? FileUtils.fileSizeBytes(at: url)) ?? 0
    }
    return (file.id, size)
  }

  private func updateVideoThumbnails(recordId: UUID, files: [FileMetadataInput]) {
    guard let file = files.first, files.count == 1, !file.isDirectory else {
      return
    }

    let videoURL = ClipRecordFileAccess.resolvedURL(path: file.path)
    guard VideoThumbnailGenerator.canGenerateThumbnail(for: videoURL) else {
      return
    }

    Task.detached(priority: .utility) { [weak self] in
      guard let self = self else { return }
      let url = ClipRecordFileAccess.resolvedURL(path: file.path)
      guard FileUtils.fileExists(at: url) else {
        await self.applyVideoThumbnail(recordId: recordId, fileID: file.id, thumbnail: nil)
        return
      }

      let startTime = Date()
      self.logger.info("🎬 开始提取视频封面: \(url.lastPathComponent)")
      await Self.backgroundFileWorkLimiter.acquire()
      let thumbnailResult = await VideoThumbnailGenerator.makeThumbnail(for: url)
      await Self.backgroundFileWorkLimiter.release()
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
        var didChange = false
        for file in files {
          if let newSize = sizesById[file.id], file.size != newSize {
            file.size = newSize
            didChange = true
          }
        }
        if didChange {
          record.bumpRenderRevision()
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
        var didChange = false
        for file in files {
          if file.id == fileID {
            if let thumbnail, file.videoThumbnail != thumbnail {
              file.videoThumbnail = thumbnail
              didChange = true
            }
            if let metadata, file.videoMetadata != metadata.encoded {
              file.videoMetadata = metadata.encoded
              didChange = true
            }
          }
        }
        if didChange {
          record.bumpRenderRevision()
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

    let savedPath = linkFaviconFileStorage.saveFavicon(image, for: recordID)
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

    return await enrichLinkRecord(recordID: recordID, url: url)
  }

  private func enrichLinkRecord(recordID: UUID, url: URL) async -> Bool {
    let urlSessionMeta = await MetadataSpider.getWebpageMetaViaURLSession(url: url.absoluteString)
    let meta: WebpageMetadata?
    if urlSessionMeta?.hasMetadataSufficientToSkipWebView == true {
      meta = urlSessionMeta
    } else {
      let webViewMeta = await MetadataSpiderWebView.getWebpageMetaViaWebview(
        url: url.absoluteString,
        timeout: 10
      )
      meta = webViewMeta?.fillingMissingValues(from: urlSessionMeta) ?? urlSessionMeta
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

  private func enqueueLinkEnrichment(_ input: LinkEnrichmentInput) {
    guard activeLinkEnrichmentCount < maximumConcurrentLinkEnrichments else {
      pendingLinkEnrichments.append(input)
      return
    }

    activeLinkEnrichmentCount += 1
    startLinkEnrichment(input)
  }

  private func startLinkEnrichment(_ input: LinkEnrichmentInput) {
    Task(priority: .utility) { [weak self] in
      guard let self else { return }
      _ = await self.enrichLinkRecord(recordID: input.recordID, url: input.url)
      await self.finishLinkEnrichment()
    }
  }

  private func finishLinkEnrichment() {
    guard !pendingLinkEnrichments.isEmpty else {
      activeLinkEnrichmentCount = max(activeLinkEnrichmentCount - 1, 0)
      return
    }

    let nextInput = pendingLinkEnrichments.removeFirst()
    startLinkEnrichment(nextInput)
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
