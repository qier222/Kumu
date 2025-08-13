import AppKit
import Logging
import Observation
import SwiftData

@Observable
class ClipboardMonitor {
  private var timer: Timer?
  private var lastChangeCount: Int = NSPasteboard.general.changeCount
  private let modelContext: ModelContext
  private let logger = Logger(label: "com.getclipo.clipboard-monitor")
  private let appFilterService: AppFilterService
  private let clipboardStorage: ClipboardStorage

  var isMonitoring: Bool = false

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
    self.appFilterService = AppFilterService()
    self.clipboardStorage = ClipboardStorage(context: modelContext)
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

  private func getSourceApplication(_ pasteboard: NSPasteboard) -> ClipRecordSource? {
    if let frontmostApp = NSWorkspace.shared.frontmostApplication,
      let appName = frontmostApp.localizedName,
      let appURL = frontmostApp.bundleURL
    {

      let bundleId = frontmostApp.bundleIdentifier ?? ""

      // 获取图标（NSImage）
      let icon = NSWorkspace.shared.icon(forFile: appURL.path)
      icon.size = NSSize(width: 24, height: 24)

      // 转换为 PNG Data
      let rep = NSBitmapImageRep(data: icon.tiffRepresentation!)
      let pngData = rep?.representation(using: .png, properties: [:])

      return ClipRecordSource(
        name: appName, bundleId: bundleId, iconData: pngData ?? Data())
    }

    return nil
  }

  func saveClipboardContent(_ pasteboard: NSPasteboard) {
    logger.info("💾 开始保存剪贴板内容")

    // 如果存在内部标记，说明是应用主动发起的粘贴，跳过保存
    if PasteboardMarker.hasMarker(pasteboard) {
      logger.info("🧯 检测到内部标记，跳过本次保存")
      return
    }

    let source = getSourceApplication(pasteboard)
    logger.info("📱 来源应用: \(source?.name ?? "Unknown") (\(source?.bundleId ?? "Unknown"))")

    // 检查应用是否在过滤列表中
    if appFilterService.shouldFilterApp(bundleId: source?.bundleId) {
      logger.info("🚫 应用 \(source?.name ?? "Unknown") 在过滤列表中，跳过保存剪贴板内容")
      return
    }

    let textContent = pasteboard.string(forType: .string)
    let imageData = pasteboard.data(forType: .tiff)
    let filesPaths = pasteboard.data(forType: .fileURL)

    logger.info(
      "💾 有文本？\(textContent != nil ? "🟢" : "🔴")｜有图片？\(imageData != nil ? "🟢" : "🔴")｜有文件？\(filesPaths != nil ? "🟢" : "🔴")"
    )

    if let textContent = textContent {
      SoundEffectService.shared.playCopySoundEffect()
      clipboardStorage.addText(textContent, source: source)
    } else {
      logger.info("⚠️ 没有找到可保存的内容")
    }
  }

  func getAppFilterService() -> AppFilterService {
    return appFilterService
  }

  deinit {
    stopMonitoring()
  }
}
