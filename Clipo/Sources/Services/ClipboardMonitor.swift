import AppKit
import Foundation
import Logging
import Observation
import SwiftData
import UniformTypeIdentifiers

final class ClipboardMonitor {
  private var timer: Timer?
  private var lastChangeCount: Int = NSPasteboard.general.changeCount
  private let modelContext: ModelContext
  private let logger = Logger(label: "com.getclipo.clipboard-monitor")
  weak var appFilterService: AppFilterService?
  weak var clipboardStorageService: ClipboardStorageService?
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

    // 确保在主线程中创建 Timer
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }

      self.timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) {
        [weak self] _ in
        guard let self = self else { return }
        let pasteboard = NSPasteboard.general
        let currentChangeCount = pasteboard.changeCount

        if currentChangeCount != self.lastChangeCount {
          self.logger.info("📄 检测到剪贴板变化: \(self.lastChangeCount) -> \(currentChangeCount)")
          self.lastChangeCount = currentChangeCount
          self.saveClipboardContent(pasteboard)
        }
      }

      self.logger.info("✅ 剪贴板监控器定时器已启动")
    }
  }

  func stopMonitoring() {
    logger.info("🛑 停止剪贴板监控")
    timer?.invalidate()
    timer = nil
    isMonitoring = false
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

  private func saveClipboardContent(_ pasteboard: NSPasteboard) {
    logger.info("💾 开始保存剪贴板内容")

    // 如果存在内部标记，说明是应用主动发起的粘贴，跳过保存
    if PasteboardMarker.hasMarker(pasteboard) {
      logger.info("🧯 检测到内部标记，跳过本次保存")
      return
    }

    // 获取来源应用
    let source =
      getSourceApplication(pasteboard) ?? ClipRecordSource(name: "Unknown", bundleId: "Unknown")
    logger.info("📱 来源应用: \(source.name) (\(source.bundleId))")

    // 检查应用是否在过滤列表中
    guard let appFilterService = appFilterService else {
      logger.error("❌ appFilterService 服务未初始化")
      return
    }
    if appFilterService.shouldFilterApp(bundleId: source.bundleId) {
      logger.info("🚫 应用 \(source.name) 在过滤列表中，跳过保存剪贴板内容")
      return
    }

    // 保存文件
    let isFileSaved = saveFile(pasteboard, source: source)
    guard !isFileSaved else {
      return
    }

    // 保存图片
    let isImageSaved = saveImage(pasteboard, source: source)
    guard !isImageSaved else {
      return
    }

    // 保存文本
    let textClipRecord = saveText(pasteboard, source: source)
    guard let textClipRecord = textClipRecord else {
      logger.info("⚠️ 没有找到可保存的内容")
      return
    }

    Task {
      let isColorUpdated = await convertClipRecordToColorIfNeeded(textClipRecord)
      if isColorUpdated { return }

      let isLinkUpdated = await convertClipRecordToLinkIfNeeded(textClipRecord)
      if isLinkUpdated { return }

      let isRichTextUpdated =
        await convertClipRecordToRichTextIfNeeded(textClipRecord, pasteboard: pasteboard)
      if isRichTextUpdated { return }
    }
  }

  private func saveImage(_ pasteboard: NSPasteboard, source: ClipRecordSource) -> Bool {
    let hasImage = pasteboard.canReadItem(withDataConformingToTypes: [
      UTType.image.identifier
    ])

    guard hasImage else {
      logger.info("⚠️ 没有找到图片数据")
      return false
    }

    guard let clipboardStorageService = clipboardStorageService else {
      logger.error("❌ clipboardStorageService 服务未初始化")
      return false
    }

    logger.info("🖼️ 检测到图片数据，保存为图片")
    soundEffectService?.playCopySoundEffect()
    let imageData = pasteboard.data(forType: .tiff)
    guard let imageData = imageData else {
      logger.error("❌ 无法获取图片数据")
      return false
    }
    guard let image = NSImage(data: imageData) else {
      logger.error("❌ 无法创建 NSImage 对象")
      return false
    }
    clipboardStorageService.addImage(source: source, imageInput: .image(image), )
    return true
  }

  private func saveFile(_ pasteboard: NSPasteboard, source: ClipRecordSource) -> Bool {
    let hasFiles = pasteboard.canReadItem(withDataConformingToTypes: [
      UTType.fileURL.identifier
    ])
    guard hasFiles else {
      logger.info("⚠️ 没有找到文件数据")
      return false
    }

    guard let clipboardStorageService = clipboardStorageService else {
      logger.error("❌ clipboardStorageService 服务未初始化")
      return false
    }

    let files =
      pasteboard.readObjects(forClasses: [NSURL.self], options: nil)?
      .compactMap { $0 as? URL } ?? []

    let fileCount = files.count
    let fileExtensions = files.map { $0.pathExtension }

    // 当只有一个文件并且文件扩展名是图片扩展名，则保存为图片
    let isSingleImageFile = fileCount == 1 && ImageUtils.isImageFileExtension(fileExtensions[0])
    if isSingleImageFile {
      let filePath = files[0].path()
      logger.info("🖼️ 检测到单个图片文件，保存为图片: \(filePath)")
      soundEffectService?.playCopySoundEffect()
      clipboardStorageService.addImage(
        source: source, imageInput: .filePath(filePath))
    } else {
      soundEffectService?.playCopySoundEffect()
      logger.info("💼 检测到 \(fileCount) 个文件，保存为文件: \(files.map { $0.path() })")
      clipboardStorageService.addFiles(source: source, files: files)
    }

    return true
  }

  private func saveText(_ pasteboard: NSPasteboard, source: ClipRecordSource) -> ClipRecord? {
    let text = pasteboard.string(forType: .string)
    guard let text = text else {
      return nil
    }

    guard let clipboardStorageService = clipboardStorageService else {
      logger.error("❌ clipboardStorageService 服务未初始化")
      return nil
    }

    soundEffectService?.playCopySoundEffect()
    let clipRecord = clipboardStorageService.addText(source: source, text: text)
    return clipRecord
  }

  private func convertClipRecordToColorIfNeeded(_ clipRecord: ClipRecord) async -> Bool {
    let text = clipRecord.text
    guard let text = text else {
      return false
    }

    let color = text.toColor()

    guard let color = color else {
      return false
    }

    guard let clipboardStorageService = clipboardStorageService else {
      logger.error("❌ clipboardStorageService 服务未初始化")
      return false
    }

    do {
      let colorString = color.toRGBAString()
      try clipboardStorageService.updateRecord(id: clipRecord.id) { record in
        record.type = .color
        record.color = colorString
      }
      logger.info("✅ 更新颜色成功: \(colorString)")
      return true
    } catch {
      logger.error("❌ 更新颜色失败: \(error)")
      return false
    }
  }

  private func convertClipRecordToLinkIfNeeded(_ clipRecord: ClipRecord) async -> Bool {
    let text = clipRecord.text
    guard let text = text else {
      return false
    }

    let url = URL(string: text)

    guard let url = url else {
      return false
    }

    guard url.scheme == "http" || url.scheme == "https" else {
      return false
    }

    guard let clipboardStorageService = clipboardStorageService else {
      logger.error("❌ clipboardStorageService 服务未初始化")
      return false
    }

    let meta = await HtmlUtils.getWebpageMetaFromURLSession(url: url.absoluteString)

    do {
      try clipboardStorageService.updateRecord(id: clipRecord.id) { record in
        record.type = .link
        if let meta = meta {
          record.linkTitle = meta.title
          record.linkImage = resizeOGImage(meta.image)
          record.linkFavicon = meta.favicon
        }
      }
      logger.info("✅ 更新链接成功: \(url.absoluteString)")
    } catch {
      logger.error("❌ 更新链接失败: \(error)")
    }

    // 如果 meta 信息缺失了部分，则使用 WebView 获取
    if meta?.title == nil || meta?.image == nil || meta?.favicon == nil {
      let newMeta = await WebViewMetaExtractor.getWebpageMetaFromWebView(
        url: url.absoluteString, timeout: 10)
      if newMeta != nil {
        logger.info("🌐 getWebpageMetaFromWebView 获取 meta 信息: \(newMeta)")
        do {
          try clipboardStorageService.updateRecord(id: clipRecord.id) { record in
            record.type = .link
            record.linkTitle = meta?.title ?? newMeta?.title
            if meta?.image == nil, let image = newMeta?.image {
              record.linkImage = resizeOGImage(image)
            }
            record.linkFavicon = meta?.favicon ?? newMeta?.favicon
          }
          logger.info("✅ getWebpageMetaFromWebView 更新链接成功: \(url.absoluteString)")
        } catch {
          logger.error("❌ getWebpageMetaFromWebView 更新链接失败: \(error)")
        }
      }
    }

    return true
  }

  private func convertClipRecordToRichTextIfNeeded(
    _ clipRecord: ClipRecord, pasteboard: NSPasteboard
  ) async -> Bool {
    let rtf = pasteboard.string(forType: .rtf)
    let html = pasteboard.string(forType: .html)

    guard rtf != nil || html != nil else {
      logger.info("⚠️ 没有找到富文本数据")
      return false
    }

    guard let clipboardStorageService = clipboardStorageService else {
      logger.error("❌ clipboardStorageService 服务未初始化")
      return false
    }

    do {
      try clipboardStorageService.updateRecord(id: clipRecord.id) { record in
        record.type = .richText
        record.richText = rtf ?? html
        record.richTextFormat = rtf != nil ? .rtf : .html
      }
      logger.info("✅ 更新富文本成功")
      return true
    } catch {
      logger.error("❌ 更新富文本失败: \(error)")
      return false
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
