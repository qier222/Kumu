import AppKit
import Defaults
import Foundation
import Logging
import Observation
import SwiftData
import UniformTypeIdentifiers

enum PasteboardSnapshotResolver {
  static let remoteClipboardType = NSPasteboard.PasteboardType("com.apple.is-remote-clipboard")

  /// 仅将显式声明为 file-url 且目标真实存在的条目识别为文件。
  static func explicitExistingFileURLs(from items: [NSPasteboardItem]) -> [URL] {
    items.compactMap { item in
      guard item.types.contains(.fileURL) else {
        return nil
      }

      guard let rawFileURL = item.string(forType: .fileURL) else {
        return nil
      }

      let normalizedURL = FileUtils.normalizedFileURL(fromPath: rawFileURL)
      guard FileUtils.fileExists(at: normalizedURL) else {
        return nil
      }

      return normalizedURL
    }
  }

  static func firstString(for type: NSPasteboard.PasteboardType, in items: [NSPasteboardItem])
    -> String?
  {
    items.lazy.compactMap { $0.string(forType: type) }.first
  }

  static func firstImageData(in items: [NSPasteboardItem]) -> Data? {
    for item in items {
      if let tiffData = item.data(forType: .tiff), !tiffData.isEmpty {
        return tiffData
      }

      for type in item.types {
        guard let itemType = UTType(type.rawValue), itemType.conforms(to: .image) else {
          continue
        }

        guard let data = item.data(forType: type), !data.isEmpty else {
          continue
        }

        return data
      }
    }

    return nil
  }

  /// 判断当前快照是否来自通用剪贴板。
  static func isRemoteClipboard(
    pasteboardTypes: [NSPasteboard.PasteboardType],
    items: [NSPasteboardItem]
  ) -> Bool {
    if pasteboardTypes.contains(remoteClipboardType) {
      return true
    }

    return items.contains { item in
      item.types.contains(remoteClipboardType)
    }
  }
}

final class PasteboardMonitor {
  private struct PasteboardSnapshot {
    let source: ClipRecordSource
    let isRemoteClipboard: Bool
    let files: [URL]
    let imageData: Data?
    let text: String?
    let richText: String?
    let richTextFormat: RichTextFormat?
  }

  private var monitoringTask: Task<Void, Never>?
  private var lastChangeCount: Int = NSPasteboard.general.changeCount
  private let logger = Logger(label: Constants.loggerLabel("pasteboard-monitor"))
  weak var ignoreAppsService: IgnoreAppsService?
  weak var clipRecordStorageService: ClipRecordStorageService?
  weak var soundEffectService: SoundEffectService?
  weak var usageStatsStorageService: UsageStatsStorageService?

  var isMonitoring: Bool = false

  init() {}

  func startMonitoring(interval: TimeInterval = 0.5) {
    guard !isMonitoring else {
      logger.warning("⚠️ 剪贴板监控器已在运行中")
      return
    }

    logger.info("🔄 开始监控剪贴板，监控间隔: \(interval) 秒")
    logger.info("📋 当前剪贴板变化计数: \(NSPasteboard.general.changeCount)")

    isMonitoring = true

    monitoringTask = Task(priority: .utility) { [weak self] in
      guard let self = self else { return }

      while !Task.isCancelled {
        await self.pollPasteboard()
        try? await Task.sleep(for: .seconds(interval))
      }
    }

    logger.info("✅ 剪贴板监控器定时器已启动")
  }

  func stopMonitoring() {
    logger.info("🛑 停止剪贴板监控")
    isMonitoring = false
    monitoringTask?.cancel()
    monitoringTask = nil
    logger.info("✅ 剪贴板监控器已停止")
  }

  deinit {
    stopMonitoring()
  }

  private func getSourceApplication(_ pasteboard: NSPasteboard) -> ClipRecordSource? {
    if let frontmostApp = NSWorkspace.shared.frontmostApplication,
      let appName = frontmostApp.localizedName
    {
      let bundleId = frontmostApp.bundleIdentifier ?? ""
      return ClipRecordSource(name: appName, bundleId: bundleId)
    }

    return nil
  }

  private func pollPasteboard() async {
    let currentChangeCount = await MainActor.run { NSPasteboard.general.changeCount }

    guard currentChangeCount != lastChangeCount else {
      return
    }

    logger.info("📄 检测到剪贴板变化: \(lastChangeCount) -> \(currentChangeCount)")
    lastChangeCount = currentChangeCount

    guard let snapshot = await MainActor.run(
      resultType: PasteboardSnapshot?.self,
      body: { makeSnapshot() }
    ) else {
      return
    }

    await handleSnapshot(snapshot)
  }

  @MainActor
  private func makeSnapshot() -> PasteboardSnapshot? {
    let pasteboard = NSPasteboard.general

    // 如果存在内部标记，说明是应用主动发起的粘贴，跳过保存
    if PasteboardMarker.hasMarker(pasteboard) {
      logger.info("🧯 检测到内部标记，跳过本次保存")
      return nil
    }

    let snapshotChangeCount = pasteboard.changeCount
    let pasteboardTypes = pasteboard.types ?? []
    let items = pasteboard.pasteboardItems ?? []
    let files = PasteboardSnapshotResolver.explicitExistingFileURLs(from: items)
    let imageData = PasteboardSnapshotResolver.firstImageData(in: items)
    let text = PasteboardSnapshotResolver.firstString(for: .string, in: items)
    let rtf = PasteboardSnapshotResolver.firstString(for: .rtf, in: items)
    let html = PasteboardSnapshotResolver.firstString(for: .html, in: items)

    guard pasteboard.changeCount == snapshotChangeCount else {
      logger.info("🌀 采样期间剪贴板再次变化，放弃本次快照")
      return nil
    }

    let isRemoteClipboard = PasteboardSnapshotResolver.isRemoteClipboard(
      pasteboardTypes: pasteboardTypes,
      items: items
    )
    if isRemoteClipboard && !Defaults[.saveRemoteClipboardContent] {
      logger.info("📡 检测到通用剪贴板内容，已按设置跳过保存")
      return nil
    }

    // 获取来源应用
    let source =
      getSourceApplication(pasteboard) ?? ClipRecordSource(name: "Unknown", bundleId: "Unknown")
    logger.info("📱 来源应用: \(source.name) (\(source.bundleId))")

    // 通用剪贴板内容没有可靠的本机来源应用信息，因此不参与应用过滤
    if !isRemoteClipboard {
      guard let ignoreAppsService = ignoreAppsService else {
        logger.error("❌ ignoreAppsService not initialized")
        return nil
      }
      if ignoreAppsService.shouldIgnoreApp(bundleId: source.bundleId) {
        logger.info("🚫 应用 \(source.name) 在忽略列表中，跳过保存剪贴板内容")
        return nil
      }
    }

    guard !files.isEmpty || imageData != nil || text != nil || rtf != nil || html != nil else {
      logger.info("⚠️ 没有找到可保存的内容")
      return nil
    }

    return PasteboardSnapshot(
      source: source,
      isRemoteClipboard: isRemoteClipboard,
      files: files,
      imageData: imageData,
      text: text,
      richText: rtf ?? html,
      richTextFormat: rtf != nil ? .rtf : (html != nil ? .html : nil)
    )
  }

  private func handleSnapshot(_ snapshot: PasteboardSnapshot) async {
    logger.info("💾 开始保存剪贴板内容")

    let isFileSaved = await saveFile(from: snapshot)
    guard !isFileSaved else {
      return
    }

    let isImageSaved = await saveImage(from: snapshot)
    guard !isImageSaved else {
      return
    }

    guard let text = snapshot.text else {
      logger.info("⚠️ 没有找到文本内容")
      return
    }

    guard let textRecordID = await saveText(text, snapshot: snapshot) else {
      logger.info("⚠️ 文本内容保存失败")
      return
    }

    var finalContentType: ClipRecordType = .text
    let isColorUpdated = await convertClipRecordToColorIfNeeded(recordID: textRecordID, text: text)
    if isColorUpdated {
      finalContentType = .color
    }

    if finalContentType == .text {
      let isLinkUpdated = await convertClipRecordToLinkIfNeeded(recordID: textRecordID, text: text)
      if isLinkUpdated {
        finalContentType = .link
      }
    }

    if finalContentType == .text {
      let isRichTextUpdated = await convertClipRecordToRichTextIfNeeded(
        recordID: textRecordID,
        richText: snapshot.richText,
        format: snapshot.richTextFormat
      )
      if isRichTextUpdated {
        finalContentType = .richText
      }
    }

    await usageStatsStorageService?.recordCopy(
      source: snapshot.source,
      contentType: finalContentType,
      recordID: textRecordID
    )
  }

  private func saveImage(from snapshot: PasteboardSnapshot) async -> Bool {
    guard let imageData = snapshot.imageData else {
      logger.info("⚠️ 没有找到图片数据")
      return false
    }

    logger.info("🖼️ 检测到图片数据，保存为图片")
    guard NSImage(data: imageData) != nil else {
      logger.error("❌ 无法创建 NSImage 对象")
      return false
    }

    playCopySoundIfNeeded(for: snapshot)
    guard
      let recordID = await clipRecordStorageService?.addImage(
        source: snapshot.source,
        imageInput: .imageData(imageData)
      )
    else {
      return false
    }
    await usageStatsStorageService?.recordCopy(
      source: snapshot.source,
      contentType: .image,
      recordID: recordID
    )
    return true
  }

  private func saveFile(from snapshot: PasteboardSnapshot) async -> Bool {
    guard !snapshot.files.isEmpty else {
      logger.info("⚠️ 没有找到文件数据")
      return false
    }

    let existingFiles = snapshot.files.filter { FileUtils.fileExists(at: $0) }
    guard !existingFiles.isEmpty else {
      logger.info("⚠️ 文件候选不存在，回退为其他内容类型")
      return false
    }

    let fileCount = existingFiles.count
    let fileExtensions = existingFiles.map { $0.pathExtension }

    // 当只有一个文件并且文件扩展名是图片扩展名，则保存为图片
    let isSingleImageFile = fileCount == 1 && ImageUtils.isImageFileExtension(fileExtensions[0])
    if isSingleImageFile {
      let filePath = existingFiles[0].path()
      let decodedFilePath = filePath.removingPercentEncoding ?? filePath
      logger.info("🖼️ 检测到单个图片文件，保存为图片")
      playCopySoundIfNeeded(for: snapshot)
      guard
        let recordID = await clipRecordStorageService?.addImage(
          source: snapshot.source, imageInput: .filePath(decodedFilePath))
      else {
        return false
      }
      await usageStatsStorageService?.recordCopy(
        source: snapshot.source,
        contentType: .image,
        recordID: recordID
      )
      return true
    }

    let isSingleVideoFile =
      fileCount == 1
      && ((try? existingFiles[0].resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true)
      && VideoThumbnailGenerator.canGenerateThumbnail(for: existingFiles[0])
    let contentType: ClipRecordType = isSingleVideoFile ? .video : .files

    logger.info("💼 检测到 \(fileCount) 个文件")
    playCopySoundIfNeeded(for: snapshot)
    guard let recordID = await clipRecordStorageService?.addFiles(source: snapshot.source, files: existingFiles)
    else {
      return false
    }
    await usageStatsStorageService?.recordCopy(
      source: snapshot.source,
      contentType: contentType,
      recordID: recordID
    )
    return true
  }

  private func saveText(_ text: String, snapshot: PasteboardSnapshot) async -> UUID? {
    guard let clipRecordStorageService = clipRecordStorageService else {
      logger.error("❌ clipRecordStorageService 服务未初始化")
      return nil
    }

    playCopySoundIfNeeded(for: snapshot)
    return await clipRecordStorageService.addText(source: snapshot.source, text: text)
  }

  private func playCopySoundIfNeeded(for snapshot: PasteboardSnapshot) {
    playCopySoundIfNeeded(isRemoteClipboard: snapshot.isRemoteClipboard)
  }

  private func playCopySoundIfNeeded(isRemoteClipboard: Bool) {
    guard !isRemoteClipboard else {
      logger.info("🔇 通用剪贴板内容保存为静默模式")
      return
    }

    soundEffectService?.playCopySoundEffect()
  }

  private func convertClipRecordToColorIfNeeded(recordID: UUID, text: String) async -> Bool {
    let color = text.toColor()

    guard let color = color else {
      return false
    }

    let colorString = color.toRGBAString()
    guard let clipRecordStorageService = clipRecordStorageService else {
      logger.error("❌ clipRecordStorageService 服务未初始化")
      return false
    }

    return await clipRecordStorageService.updateRecordToColor(id: recordID, color: colorString)
  }

  private func convertClipRecordToLinkIfNeeded(recordID: UUID, text: String) async -> Bool {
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

    guard let clipRecordStorageService = clipRecordStorageService else {
      logger.error("❌ clipRecordStorageService 服务未初始化")
      return false
    }

    let metadata = LinkMetadataUpdate(
      title: meta?.title,
      image: resizeOGImage(meta?.image),
      favicon: meta?.favicon
    )
    let updated = await clipRecordStorageService.updateRecordToLink(id: recordID, metadata: metadata)
    if updated {
      logger.info("✅ 更新链接成功: \(url.absoluteString)")
    }
    return updated
  }

  private func convertClipRecordToRichTextIfNeeded(
    recordID: UUID,
    richText: String?,
    format: RichTextFormat?
  ) async -> Bool {
    guard let richText = richText, let format = format else {
      logger.info("⚠️ 没有找到富文本数据")
      return false
    }

    guard let clipRecordStorageService = clipRecordStorageService else {
      logger.error("❌ clipRecordStorageService 服务未初始化")
      return false
    }

    return await clipRecordStorageService.updateRecordToRichText(
      id: recordID,
      richText: richText,
      format: format
    )
  }

  private func resizeOGImage(_ imageData: Data?) -> Data? {
    guard let imageData = imageData else {
      return nil
    }

    let image = NSImage(data: imageData)

    guard let image = image else {
      return nil
    }

    let resizedImage = image.resized(
      .maxSize(CGSize(width: UISizes.CardContentWidth * 2, height: 132 * 2)))
    return resizedImage.tiffRepresentation
  }
}
