import AppKit
import ApplicationServices
import Carbon
import Logging
import SwiftData

final class PasteService {
  private let logger = Logger(label: Constants.loggerLabel("paste-service"))
  weak var mainWindowManager: MainWindowManager?
  weak var usageStatsStorageService: UsageStatsStorageService?
  weak var appState: AppState?
  private let activationCheckIntervalNs: UInt64 = 10_000_000
  private let activationTimeoutNs: UInt64 = 300_000_000
  private var pendingPasteTask: Task<Void, Never>?

  init() {}

  deinit {
    pendingPasteTask?.cancel()
  }

  // 统一对外粘贴入口
  func paste(_ record: ClipRecord) {
    performPaste(record) {
      self.copyToPasteboard(record)
    }
  }

  func pasteAsPlainText(_ record: ClipRecord) {
    guard let text = plainTextContent(for: record) else {
      logger.warning("⚠️ 当前卡片不支持纯文本粘贴: \(record.type.rawValue)")
      return
    }

    performPaste(record) {
      self.writeTextToPasteboard(text)
    }
  }

  func pasteText(_ text: String, from record: ClipRecord) {
    performPaste(record) {
      self.writeTextToPasteboard(text)
    }
  }

  func canPasteAsPlainText(_ record: ClipRecord) -> Bool {
    plainTextContent(for: record) != nil
  }

  func plainTextContent(for record: ClipRecord) -> String? {
    switch record.type {
    case .text, .richText, .color, .link:
      return record.text
    case .files, .video:
      guard let paths = record.files?.map(\.path), !paths.isEmpty else {
        return nil
      }
      return paths.joined(separator: "\n")
    case .image:
      return nil
    }
  }

  private func performPaste(_ record: ClipRecord, preparePasteboard: () -> Bool) {
    switch AccessibilityPermissionService.shared.requestPastePermissionChoice() {
    case .directPaste:
      break
    case .copyToPasteboard:
      guard preparePasteboard() else {
        logger.error("❌ 写入剪贴板失败，无法复制内容")
        return
      }
      logger.info("📋 已复制内容到剪贴板，跳过直接粘贴")
      return
    case .dismissed:
      logger.warning("⚠️ 缺少直接粘贴权限，取消粘贴")
      return
    }

    let targetApp = mainWindowManager?.getPasteTargetApp()

    guard preparePasteboard() else {
      logger.error("❌ 写入剪贴板失败，取消发送粘贴快捷键")
      return
    }

    // 粘贴前立即收起主窗口，避免动画期间继续占用键盘焦点
    mainWindowManager?.disableKeyWindowForPaste()
    mainWindowManager?.hide(animated: false)

    // 聚焦到粘贴目标应用
    mainWindowManager?.focusOnPasteTargetApp()

    let recordID = record.id
    let recordType = record.type
    let usageTarget = UsageAppTarget(app: targetApp)
    Task { [usageStatsStorageService] in
      await usageStatsStorageService?.recordPaste(
        target: usageTarget,
        contentType: recordType,
        recordID: recordID
      )
      await Services.shared.clipRecordStorageService.incrementPasteStats(recordID: recordID)
    }

    pendingPasteTask?.cancel()
    pendingPasteTask = Task { @MainActor [weak self] in
      guard let self = self else { return }

      await self.waitForTargetAppToActivate(targetApp)
      guard !Task.isCancelled else { return }
      self.sendPasteKeyCommand()
      self.mainWindowManager?.restoreKeyWindowAfterPaste()
      self.pendingPasteTask = nil
    }
  }

  @discardableResult
  func copyToPasteboard(_ record: ClipRecord) -> Bool {
    let didCopy: Bool
    switch record.type {
    case .text, .color, .link:
      guard let text = record.text else {
        logger.error("❌ 该文本记录无内容，无法粘贴")
        return false
      }
      didCopy = writeTextToPasteboard(text)
    case .image:
      if record.imageFilePath != nil {
        didCopy = writeImageToPasteboard(record)
      } else {
        logger.error("❌ 找不到图片数据，无法粘贴")
        notifyPasteFailure(L10n.shared["paste.error.image_unreadable"])
        return false
      }
    case .files, .video:
      if let paths = record.files?.map(\.path), !paths.isEmpty {
        didCopy = writeFilesToPasteboard(paths)
      } else {
        logger.error("❌ 找不到文件路径，无法粘贴")
        notifyPasteFailure(L10n.shared["paste.error.files_unreadable"])
        return false
      }
    case .richText:
      if let richText = record.richText {
        didCopy = writeRichTextToPasteboard(richText, format: record.richTextFormat ?? .rtf)
      } else {
        logger.error("❌ 找不到富文本数据，无法粘贴")
        return false
      }
    }

    guard didCopy else {
      return false
    }

    return true
  }

  // 粘贴文本内容到当前活跃的应用
  private func writeTextToPasteboard(_ text: String) -> Bool {
    logger.info("📝 开始复制文本内容到剪贴板")

    // 将文本设置到剪贴板
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    let success = pasteboard.setString(text, forType: .string)

    guard success else {
      logger.error("❌ 写入文本到剪贴板失败")
      return false
    }

    PasteboardMarker.mark(pasteboard)
    return true
  }

  // 粘贴图片内容到当前活跃的应用
  private func writeImageToPasteboard(_ record: ClipRecord) -> Bool {
    logger.info("🖼️ 开始粘贴图片内容...")

    guard let filePath = record.imageFilePath else {
      logger.error("❌ 找不到图片路径，无法粘贴")
      notifyPasteFailure(L10n.shared["paste.error.image_unreadable"])
      return false
    }

    let imageURL = ClipRecordFileAccess.resolvedURL(path: filePath)

    let image = NSImage(contentsOfFile: imageURL.path)
    guard let image = image else {
      logger.error(
        "❌ 无法从文件路径获取图片: \(imageURL.path), recordID=\(record.id.uuidString)"
      )
      notifyPasteFailure(L10n.shared["paste.error.image_unreadable"])
      return false
    }

    // 将图片设置到剪贴板
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    let success = pasteboard.writeObjects([image])
    guard success else {
      logger.error("❌ 写入图片到剪贴板失败")
      return false
    }

    // 添加内部标记，供监控跳过
    PasteboardMarker.mark(pasteboard)
    return true
  }

  // 粘贴富文本内容到当前活跃的应用
  private func writeRichTextToPasteboard(_ richText: String, format: RichTextFormat) -> Bool {
    logger.info("📄 开始粘贴富文本内容，格式: \(format)")

    // 先完成数据准备与解析，避免在 clearContents() 之后因转换耗时或失败而清空系统剪贴板
    guard let payloadData = richText.data(using: .utf8) else {
      logger.error("❌ 无法将富文本字符串转换为 UTF-8 数据")
      return false
    }

    let preparedAttributedString: NSAttributedString?
    if format == .html {
      do {
        preparedAttributedString = try NSAttributedString(
          data: payloadData,
          options: [.documentType: NSAttributedString.DocumentType.html],
          documentAttributes: nil
        )
        logger.info("✅ 成功将 HTML 转换为 NSAttributedString")
      } catch {
        logger.error("❌ HTML 转 NSAttributedString 失败，将回退到原始 HTML: \(error)")
        preparedAttributedString = nil
      }
    } else {
      preparedAttributedString = nil
    }

    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    var success = false

    if format == .rtf {
      success = pasteboard.setData(payloadData, forType: .rtf)
      if success {
        logger.info("✅ 成功设置 RTF 数据到剪贴板")
      } else {
        logger.error("❌ 设置 RTF 数据到剪贴板失败")
      }
    } else {
      if let attributedString = preparedAttributedString {
        success = pasteboard.writeObjects([attributedString])
        if success {
          logger.info("✅ 成功使用 writeObjects 写入 NSAttributedString")
        } else {
          logger.error("❌ 使用 writeObjects 写入 NSAttributedString 失败，尝试回退原始 HTML")
        }
      }

      if !success {
        success = pasteboard.setData(payloadData, forType: .html)
        if success {
          logger.info("✅ 回退：成功设置 HTML 数据到剪贴板")
        } else {
          logger.error("❌ 回退：设置 HTML 数据到剪贴板也失败")
        }
      }
    }

    if !success {
      logger.error("❌ 富文本粘贴设置失败")
      return false
    }

    // 添加内部标记，供监控跳过
    PasteboardMarker.mark(pasteboard)
    return true
  }

  // 粘贴文件路径到当前活跃的应用
  private func writeFilesToPasteboard(_ filePaths: [String]) -> Bool {
    logger.info("📁 开始粘贴文件内容，文件数量: \(filePaths.count)")

    // 验证文件是否存在
    let existingFiles = filePaths.filter { filePath in
      let exists = FileManager.default.fileExists(atPath: filePath)
      return exists
    }

    guard !existingFiles.isEmpty else {
      logger.error("❌ 没有有效的文件可以粘贴")
      notifyPasteFailure(L10n.shared["paste.error.files_unreadable"])
      return false
    }

    if existingFiles.count != filePaths.count {
      logger.warning("⚠️ 部分文件不存在，有效文件数量: \(existingFiles.count)/\(filePaths.count)")
    }

    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    // 方法1: 使用 writeObjects 写入 NSURL 对象（推荐方式）
    let fileURLs = existingFiles.compactMap { URL(fileURLWithPath: $0) }
    let success = pasteboard.writeObjects(fileURLs as [NSPasteboardWriting])

    if success {
      logger.info("✅ 成功使用 writeObjects 写入文件到剪贴板")
    } else {
      logger.error("❌ 使用 writeObjects 写入文件失败，尝试备用方法")

      // 方法2: 备用方法 - 直接设置文件路径字符串
      let filePathsString = existingFiles.joined(separator: "\n")
      let stringSuccess = pasteboard.setString(filePathsString, forType: .string)

      if stringSuccess {
        logger.info("✅ 备用方法成功：将文件路径作为文本写入剪贴板")
      } else {
        logger.error("❌ 备用方法也失败：无法将文件路径写入剪贴板")
        return false
      }
    }

    // 添加内部标记，供监控跳过
    PasteboardMarker.mark(pasteboard)

    logger.info("📁 文件粘贴设置完成")
    return true
  }

  // 发送 Cmd+V 键盘事件
  private func sendPasteKeyCommand() {
    logger.info("⌨️ 发送 Cmd+V 键盘事件")

    // 再次确认目标应用是否活跃
    let (appName, _) = getCurrentActiveApp()
    if let appName = appName {
      logger.info("🎯 目标应用: \(appName)")
    } else {
      logger.warning("⚠️ 无法确认目标应用，但继续执行粘贴")
    }

    // 创建 Cmd+V 键盘事件
    let cmdKeyDown = CGEvent(
      keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)
    let cmdKeyUp = CGEvent(
      keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)

    // 设置 Command 修饰键
    cmdKeyDown?.flags = .maskCommand
    cmdKeyUp?.flags = .maskCommand

    // 发送事件
    cmdKeyDown?.post(tap: .cgSessionEventTap)
    cmdKeyUp?.post(tap: .cgSessionEventTap)

    logger.info("✅ 粘贴键盘事件已发送")
    return
  }

  @MainActor
  private func waitForTargetAppToActivate(_ targetApp: NSRunningApplication?) async {
    guard let targetApp = targetApp else {
      logger.warning("⚠️ 未记录到粘贴目标应用，跳过激活确认")
      return
    }

    let targetPID = targetApp.processIdentifier
    let maxAttempts = Int(activationTimeoutNs / activationCheckIntervalNs)

    for attempt in 0..<maxAttempts {
      if Task.isCancelled {
        return
      }
      if NSWorkspace.shared.frontmostApplication?.processIdentifier == targetPID {
        logger.info("✅ 已确认目标应用激活: \(targetApp.localizedName ?? "Unknown")")
        return
      }

      if attempt == 0 {
        logger.info("⏳ 等待目标应用激活: \(targetApp.localizedName ?? "Unknown")")
      }

      try? await Task.sleep(nanoseconds: activationCheckIntervalNs)
    }

    logger.warning("⚠️ 等待目标应用激活超时，继续发送粘贴事件")
  }

  private func notifyPasteFailure(_ message: String) {
    guard let appState else { return }
    if Thread.isMainThread {
      MainActor.assumeIsolated {
        appState.showToast(message)
      }
    } else {
      Task { @MainActor in
        appState.showToast(message)
      }
    }
  }

  // 获取当前活跃应用信息
  func getCurrentActiveApp() -> (name: String?, bundleId: String?) {
    if let frontmostApp = NSWorkspace.shared.frontmostApplication {
      let appName = frontmostApp.localizedName
      let bundleId = frontmostApp.bundleIdentifier

      logger.info("🎯 当前活跃应用: \(appName ?? "Unknown") (\(bundleId ?? "Unknown"))")
      return (appName, bundleId)
    }

    logger.warning("⚠️ 无法获取当前活跃应用信息")
    return (nil, nil)
  }
}
