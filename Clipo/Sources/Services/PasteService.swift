//
//  PasteService.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import AppKit
import ApplicationServices
import Carbon
import Logging

@Observable
class PasteService {
  private let logger = Logger(label: "clipo.paste-service")

  // 检查是否有辅助功能权限
  func checkAccessibilityPermission() -> Bool {
    let checkOptionPrompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    let options = [checkOptionPrompt: true]
    let accessEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)

    if !accessEnabled {
      logger.warning("⚠️ 需要辅助功能权限才能使用粘贴功能")
    } else {
      logger.info("✅ 辅助功能权限已获得")
    }

    return accessEnabled
  }

  // 请求辅助功能权限
  func requestAccessibilityPermission() {
    logger.info("🔒 正在请求辅助功能权限...")

    let checkOptionPrompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    let options = [checkOptionPrompt: true]

    // 这会打开系统偏好设置的辅助功能面板
    _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
  }

  // 粘贴文本内容到当前活跃的应用
  func pasteText(_ text: String) -> Bool {
    guard checkAccessibilityPermission() else {
      logger.error("❌ 缺少辅助功能权限，无法执行粘贴操作")
      return false
    }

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
  func pasteImage(_ imageData: Data) -> Bool {
    guard checkAccessibilityPermission() else {
      logger.error("❌ 缺少辅助功能权限，无法执行粘贴操作")
      return false
    }

    logger.info("🖼️ 开始粘贴图片内容...")

    // 将图片设置到剪贴板
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()

    if let image = NSImage(data: imageData) {
      pasteboard.writeObjects([image])
      // 添加内部标记，供监控跳过
      PasteboardMarker.mark(pasteboard)

      // 发送 Cmd+V 键盘事件来粘贴
      return sendPasteKeyCommand()
    } else {
      logger.error("❌ 无法从数据创建图片")
      return false
    }
  }

  // 粘贴富文本内容到当前活跃的应用
  func pasteRichText(_ richTextData: Data) -> Bool {
    guard checkAccessibilityPermission() else {
      logger.error("❌ 缺少辅助功能权限，无法执行粘贴操作")
      return false
    }

    logger.info("📄 开始粘贴富文本内容...")

    // 将富文本设置到剪贴板
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setData(richTextData, forType: .rtf)
    // 添加内部标记，供监控跳过
    PasteboardMarker.mark(pasteboard)

    // 发送 Cmd+V 键盘事件来粘贴
    return sendPasteKeyCommand()
  }

  // 粘贴文件路径到当前活跃的应用（作为文本）
  func pasteFiles(_ filePaths: [String]) -> Bool {
    guard checkAccessibilityPermission() else {
      logger.error("❌ 缺少辅助功能权限，无法执行粘贴操作")
      return false
    }

    logger.info("📁 开始粘贴文件路径: \(filePaths)")

    // 将文件路径作为文本粘贴
    let filePathsText = filePaths.joined(separator: "\n")
    return pasteText(filePathsText)
  }

  // 发送 Cmd+V 键盘事件
  private func sendPasteKeyCommand() -> Bool {
    logger.info("⌨️ 发送 Cmd+V 键盘事件")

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

    if result == .success, let app = focusedApp {
      var focusedElement: CFTypeRef?
      let elementResult = AXUIElementCopyAttributeValue(
        app as! AXUIElement, kAXFocusedUIElementAttribute as CFString, &focusedElement)

      if elementResult == .success, let element = focusedElement {
        logger.info("✅ 成功获取焦点元素")
        return (element as! AXUIElement)
      }
    }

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
