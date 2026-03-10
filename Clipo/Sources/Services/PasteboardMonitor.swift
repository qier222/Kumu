import AppKit
import Foundation
import Logging
import Observation
import SwiftData
import UniformTypeIdentifiers

final class PasteboardMonitor {
  private struct PasteboardSnapshot {
    let source: ClipRecordSource
    let files: [URL]
    let imageData: Data?
    let text: String?
    let richText: String?
    let richTextFormat: RichTextFormat?
  }

  private var monitoringTask: Task<Void, Never>?
  private var lastChangeCount: Int = NSPasteboard.general.changeCount
  private let modelContext: ModelContext
  private let logger = Logger(label: "com.getclipo.pasteboard-monitor")
  weak var ignoreAppsService: IgnoreAppsService?
  weak var clipRecordStorageService: ClipRecordStorageService?
  weak var soundEffectService: SoundEffectService?

  var isMonitoring: Bool = false

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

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

    guard let snapshot = await MainActor.run(body: makeSnapshot) else {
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

    // 获取来源应用
    let source =
      getSourceApplication(pasteboard) ?? ClipRecordSource(name: "Unknown", bundleId: "Unknown")
    logger.info("📱 来源应用: \(source.name) (\(source.bundleId))")

    // 检查应用是否在过滤列表中
    guard let ignoreAppsService = ignoreAppsService else {
      logger.error("❌ ignoreAppsService not initialized")
      return nil
    }
    if ignoreAppsService.shouldIgnoreApp(bundleId: source.bundleId) {
      logger.info("🚫 应用 \(source.name) 在忽略列表中，跳过保存剪贴板内容")
      return nil
    }

    let files =
      pasteboard.readObjects(forClasses: [NSURL.self], options: nil)?
      .compactMap { $0 as? URL } ?? []
    let imageData =
      pasteboard.canReadItem(withDataConformingToTypes: [UTType.image.identifier])
      ? pasteboard.data(forType: .tiff) : nil
    let text = pasteboard.string(forType: .string)
    let rtf = pasteboard.string(forType: .rtf)
    let html = pasteboard.string(forType: .html)

    guard !files.isEmpty || imageData != nil || text != nil || rtf != nil || html != nil else {
      logger.info("⚠️ 没有找到可保存的内容")
      return nil
    }

    return PasteboardSnapshot(
      source: source,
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

    guard let textRecordID = await saveText(text, source: snapshot.source) else {
      logger.info("⚠️ 文本内容保存失败")
      return
    }

    let isColorUpdated = await convertClipRecordToColorIfNeeded(recordID: textRecordID, text: text)
    if isColorUpdated { return }

    let isLinkUpdated = await convertClipRecordToLinkIfNeeded(recordID: textRecordID, text: text)
    if isLinkUpdated { return }

    _ = await convertClipRecordToRichTextIfNeeded(
      recordID: textRecordID,
      richText: snapshot.richText,
      format: snapshot.richTextFormat
    )
  }

  private func saveImage(from snapshot: PasteboardSnapshot) async -> Bool {
    guard let imageData = snapshot.imageData else {
      logger.info("⚠️ 没有找到图片数据")
      return false
    }

    logger.info("🖼️ 检测到图片数据，保存为图片")
    guard let image = NSImage(data: imageData) else {
      logger.error("❌ 无法创建 NSImage 对象")
      return false
    }

    return await MainActor.run { [weak self] in
      guard let self = self else { return false }
      guard let clipRecordStorageService = self.clipRecordStorageService else {
        self.logger.error("❌ clipRecordStorageService 服务未初始化")
        return false
      }

      self.soundEffectService?.playCopySoundEffect()
      clipRecordStorageService.addImage(source: snapshot.source, imageInput: .image(image))
      return true
    }
  }

  private func saveFile(from snapshot: PasteboardSnapshot) async -> Bool {
    guard !snapshot.files.isEmpty else {
      logger.info("⚠️ 没有找到文件数据")
      return false
    }

    let fileCount = snapshot.files.count
    let fileExtensions = snapshot.files.map { $0.pathExtension }

    // 当只有一个文件并且文件扩展名是图片扩展名，则保存为图片
    let isSingleImageFile = fileCount == 1 && ImageUtils.isImageFileExtension(fileExtensions[0])
    if isSingleImageFile {
      let filePath = snapshot.files[0].path()
      let decodedFilePath = filePath.removingPercentEncoding ?? filePath
      logger.info("🖼️ 检测到单个图片文件，保存为图片")
      return await MainActor.run { [weak self] in
        guard let self = self else { return false }
        guard let clipRecordStorageService = self.clipRecordStorageService else {
          self.logger.error("❌ clipRecordStorageService 服务未初始化")
          return false
        }

        self.soundEffectService?.playCopySoundEffect()
        clipRecordStorageService.addImage(
          source: snapshot.source, imageInput: .filePath(decodedFilePath))
        return true
      }
    }

    logger.info("💼 检测到 \(fileCount) 个文件")
    return await MainActor.run { [weak self] in
      guard let self = self else { return false }
      guard let clipRecordStorageService = self.clipRecordStorageService else {
        self.logger.error("❌ clipRecordStorageService 服务未初始化")
        return false
      }

      self.soundEffectService?.playCopySoundEffect()
      clipRecordStorageService.addFiles(source: snapshot.source, files: snapshot.files)
      return true
    }
  }

  private func saveText(_ text: String, source: ClipRecordSource) async -> UUID? {
    await MainActor.run { [weak self] in
      guard let self = self else { return nil }
      guard let clipRecordStorageService = self.clipRecordStorageService else {
        self.logger.error("❌ clipRecordStorageService 服务未初始化")
        return nil
      }

      self.soundEffectService?.playCopySoundEffect()
      let clipRecord = clipRecordStorageService.addText(source: source, text: text)
      return clipRecord?.id
    }
  }

  private func convertClipRecordToColorIfNeeded(recordID: UUID, text: String) async -> Bool {
    let color = text.toColor()

    guard let color = color else {
      return false
    }

    let colorString = color.toRGBAString()
    return await MainActor.run { [weak self] in
      guard let self = self else { return false }
      guard let clipRecordStorageService = self.clipRecordStorageService else {
        self.logger.error("❌ clipRecordStorageService 服务未初始化")
        return false
      }

      do {
        try clipRecordStorageService.updateRecord(id: recordID) { record in
          record.type = .color
          record.color = colorString
        }
        self.logger.info("✅ 更新颜色成功: \(colorString)")
        return true
      } catch {
        self.logger.error("❌ 更新颜色失败: \(error)")
        return false
      }
    }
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
    logger.info("🌐 获取到 meta 信息: \(meta)")

    return await MainActor.run { [weak self] in
      guard let self = self else { return false }
      guard let clipRecordStorageService = self.clipRecordStorageService else {
        self.logger.error("❌ clipRecordStorageService 服务未初始化")
        return false
      }

      do {
        try clipRecordStorageService.updateRecord(id: recordID) { record in
          record.type = .link
          record.linkTitle = meta?.title
          record.linkImage = self.resizeOGImage(meta?.image)
          record.linkFavicon = meta?.favicon
        }
        self.logger.info("✅  更新链接成功: \(url.absoluteString)")
        return true
      } catch {
        self.logger.error("❌  更新链接失败: \(error)")
        return false
      }
    }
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

    return await MainActor.run { [weak self] in
      guard let self = self else { return false }
      guard let clipRecordStorageService = self.clipRecordStorageService else {
        self.logger.error("❌ clipRecordStorageService 服务未初始化")
        return false
      }

      do {
        try clipRecordStorageService.updateRecord(id: recordID) { record in
          record.type = .richText
          record.richText = richText
          record.richTextFormat = format
        }
        self.logger.info("✅ 更新富文本成功")
        return true
      } catch {
        self.logger.error("❌ 更新富文本失败: \(error)")
        return false
      }
    }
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
