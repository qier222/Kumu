import AppKit
import ApplicationServices
import Carbon
import Logging
import SwiftData

final class PasteService {
  private let logger = Logger(label: "com.getclipo.paste-service")
  weak var mainWindowManager: MainWindowManager?
  private let modelContext: ModelContext

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  // 检查是否有辅助功能权限
  func checkAccessibilityPermission() -> Bool {
    // let checkOptionPrompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    // let options = [checkOptionPrompt: true]
    // let accessEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)

    // if !accessEnabled {
    //   logger.warning("⚠️ 需要辅助功能权限才能使用粘贴功能")
    // } else {
    //   logger.info("✅ 辅助功能权限已获得")
    // }

    return AXIsProcessTrusted()
  }

  // 请求辅助功能权限
  func requestAccessibilityPermission() {
    logger.info("🔒 正在请求辅助功能权限...")

    let checkOptionPrompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    let options = [checkOptionPrompt: true]

    // 这会打开系统偏好设置的辅助功能面板
    _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
  }

  // 统一对外粘贴入口
  func paste(_ record: ClipRecord) -> Bool {
    guard checkAccessibilityPermission() else {
      logger.error("❌ 缺少辅助功能权限，无法执行粘贴操作")
      return false
    }

    // 禁用主窗口焦点用于粘贴并隐藏
    mainWindowManager?.disableKeyWindowForPaste()
    mainWindowManager?.hide()

    // 聚焦到粘贴目标应用
    mainWindowManager?.focusOnPasteTargetApp()

    let success: Bool
    switch record.type {
    case .text, .color, .link:
      guard let text = record.text else {
        logger.error("❌ 该文本记录无内容，无法粘贴")
        return false
      }
      success = pasteText(text)
    case .image:
      if let filePath = record.imageFilePath {
        success = pasteImage(filePath)
      } else {
        logger.error("❌ 找不到图片数据，无法粘贴")
        return false
      }
    case .files:
      if let paths = record.files?.map(\.path), !paths.isEmpty {
        success = pasteFiles(paths)
      } else {
        logger.error("❌ 找不到文件路径，无法粘贴")
        return false
      }
    case .richText:
      if let richText = record.richText {
        success = pasteRichText(richText, format: record.richTextFormat ?? .rtf)
      } else {
        logger.error("❌ 找不到富文本数据，无法粘贴")
        return false
      }
    }

    if success {
      do {
        try modelContext.transaction {
          record.lastPasteAt = .now
          record.pasteCount += 1
        }
        logger.info("🧾 已更新粘贴统计: pasteCount=\(record.pasteCount), lastPasteAt=\(record.lastPasteAt)")
      } catch {
        logger.error("❌ 更新粘贴统计失败: \(error)")
      }
    }

    // 粘贴完成后恢复窗口焦点状态
    mainWindowManager?.restoreKeyWindowAfterPaste()

    return success
  }

  // 粘贴文本内容到当前活跃的应用
  private func pasteText(_ text: String) -> Bool {
    logger.info("📝 开始粘贴文本内容: \(text.prefix(50))...")

    // 将文本设置到剪贴板
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
    // 添加内部标记，供监控跳过
    PasteboardMarker.mark(pasteboard)

    // 发送 Cmd+V 键盘事件来粘贴
    return sendPasteKeyCommand()
  }

  // 粘贴图片内容到当前活跃的应用
  private func pasteImage(_ filePath: String) -> Bool {
    logger.info("🖼️ 开始粘贴图片内容...")

    let image = NSImage(contentsOfFile: filePath)
    guard let image = image else {
      logger.error("❌ 无法从文件路径获取图片: \(filePath)")
      // TODO: 要给用户提示文件无法读取了
      return false
    }

    // 将图片设置到剪贴板
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    pasteboard.writeObjects([image])
    // 添加内部标记，供监控跳过
    PasteboardMarker.mark(pasteboard)

    // 发送 Cmd+V 键盘事件来粘贴
    return sendPasteKeyCommand()
  }

  // 粘贴富文本内容到当前活跃的应用
  private func pasteRichText(_ richText: String, format: RichTextFormat) -> Bool {
    logger.info("📄 开始粘贴富文本内容，格式: \(format)")

    // 将富文本设置到剪贴板
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    var success = false

    if format == .rtf {
      // RTF 格式：直接使用 setData 方法
      guard let rtfData = richText.data(using: .utf8) else {
        logger.error("❌ 无法将 RTF 字符串转换为 UTF-8 数据")
        return false
      }
      success = pasteboard.setData(rtfData, forType: .rtf)
      if success {
        logger.info("✅ 成功设置 RTF 数据到剪贴板")
      } else {
        logger.error("❌ 设置 RTF 数据到剪贴板失败")
      }
    } else {
      // HTML 格式：转换为 NSAttributedString 然后使用 writeObjects
      guard let htmlData = richText.data(using: .utf8) else {
        logger.error("❌ 无法将 HTML 字符串转换为 UTF-8 数据")
        return false
      }

      // 尝试将 HTML 数据转换为 NSAttributedString
      var attributedString: NSAttributedString?
      do {
        attributedString = try NSAttributedString(
          data: htmlData,
          options: [.documentType: NSAttributedString.DocumentType.html],
          documentAttributes: nil
        )
        logger.info("✅ 成功将 HTML 转换为 NSAttributedString")
      } catch {
        logger.error("❌ HTML 转 NSAttributedString 失败: \(error)")
        // 如果转换失败，回退到直接设置 HTML 数据
        success = pasteboard.setData(htmlData, forType: .html)
        if success {
          logger.info("✅ 回退：成功设置 HTML 数据到剪贴板")
        } else {
          logger.error("❌ 回退：设置 HTML 数据到剪贴板也失败")
        }
        // 跳过后续的 writeObjects 操作
        attributedString = nil
      }

      // 如果成功转换为 NSAttributedString，使用 writeObjects
      if let attributedString = attributedString {
        success = pasteboard.writeObjects([attributedString])
        if success {
          logger.info("✅ 成功使用 writeObjects 写入 NSAttributedString")
        } else {
          logger.error("❌ 使用 writeObjects 写入 NSAttributedString 失败")
        }
      }
    }

    if !success {
      logger.error("❌ 富文本粘贴设置失败")
      return false
    }

    // 添加内部标记，供监控跳过
    PasteboardMarker.mark(pasteboard)

    // 发送 Cmd+V 键盘事件来粘贴
    return sendPasteKeyCommand()
  }

  // 粘贴文件路径到当前活跃的应用（作为文本）
  private func pasteFiles(_ filePaths: [String]) -> Bool {
    logger.info("📁 开始粘贴文件路径: \(filePaths)")

    // 将文件路径作为文本粘贴
    let filePathsText = filePaths.joined(separator: "\n")
    return pasteText(filePathsText)
  }

  // 发送 Cmd+V 键盘事件
  private func sendPasteKeyCommand() -> Bool {
    logger.info("⌨️ 发送 Cmd+V 键盘事件")

    // 添加延迟确保应用切换完成
    usleep(100_000)  // 100ms，增加延迟确保应用切换完成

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
    return true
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

  // 使用辅助功能 API 获取当前焦点元素
  func getFocusedElement() -> AXUIElement? {
    let systemWide = AXUIElementCreateSystemWide()
    var focusedApp: CFTypeRef?

    let result = AXUIElementCopyAttributeValue(
      systemWide, kAXFocusedApplicationAttribute as CFString, &focusedApp)

    // swiftlint:disable force_cast
    if result == .success, let app = focusedApp {
      var focusedElement: CFTypeRef?
      let elementResult = AXUIElementCopyAttributeValue(
        app as! AXUIElement, kAXFocusedUIElementAttribute as CFString, &focusedElement)

      if elementResult == .success, let element = focusedElement {
        logger.info("✅ 成功获取焦点元素")
        return (element as! AXUIElement)
      }
    }
    // swiftlint:enable force_cast

    logger.warning("⚠️ 无法获取当前焦点元素")
    return nil
  }

  // 直接向焦点元素插入文本（更高级的方法）
  func insertTextToFocusedElement(_ text: String) -> Bool {
    guard checkAccessibilityPermission() else {
      logger.error("❌ 缺少辅助功能权限，无法执行文本插入操作")
      return false
    }

    guard let focusedElement = getFocusedElement() else {
      logger.error("❌ 无法获取焦点元素，尝试使用标准粘贴方法")
      return pasteText(text)
    }

    logger.info("📝 直接向焦点元素插入文本: \(text.prefix(50))...")

    // 尝试设置焦点元素的值
    let textValue = text as CFString
    let result = AXUIElementSetAttributeValue(
      focusedElement, kAXValueAttribute as CFString, textValue)

    if result == .success {
      logger.info("✅ 成功直接插入文本")
      return true
    } else {
      logger.warning("⚠️ 直接插入文本失败，尝试使用键盘事件方法")
      return pasteText(text)
    }
  }
}
