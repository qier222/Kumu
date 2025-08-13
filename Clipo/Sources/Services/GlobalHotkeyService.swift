import AppKit
import Carbon.HIToolbox
import Logging

struct GlobalHotkeyService {
  private static let logger = Logger(label: "com.getclipo.hotkey")

  private static var hotKeyRef: EventHotKeyRef?
  private static var eventHandlerRef: EventHandlerRef?
  private static var actionHandler: (() -> Void)?

  static func registerToggleHotkey(action: @escaping () -> Void) {
    unregister()

    actionHandler = action

    var eventSpec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let statusInstall = InstallEventHandler(
      GetApplicationEventTarget(), hotKeyEventHandler, 1, &eventSpec, nil, &eventHandlerRef)
    if statusInstall != noErr {
      logger.error("❌ 安装热键事件处理器失败: \(statusInstall)")
    }

    let hotKeyID = EventHotKeyID(signature: OSType(0x434C_504F) /* 'CLPO' */, id: 1)
    let modifiers: UInt32 = UInt32(cmdKey) | UInt32(shiftKey)
    let statusRegister = RegisterEventHotKey(
      UInt32(kVK_ANSI_V), modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    if statusRegister == noErr {
      logger.info("⌨️ 已注册系统级热键 Cmd+Shift+V")
    } else {
      logger.error("❌ 注册系统级热键失败: \(statusRegister)")
    }
  }

  static func unregister() {
    if let ref = hotKeyRef {
      UnregisterEventHotKey(ref)
      hotKeyRef = nil
      logger.info("🧹 已注销系统级热键")
    }
    if let handler = eventHandlerRef {
      RemoveEventHandler(handler)
      eventHandlerRef = nil
    }
    actionHandler = nil
  }

  static func handleHotKeyEvent(_ event: EventRef?) {
    guard let event else { return }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
      event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
      MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
    if status == noErr, hotKeyID.signature == OSType(0x434C_504F), hotKeyID.id == 1 {
      logger.info("🔑 系统级热键触发 Cmd+Shift+V")
      actionHandler?()
    }
  }
}

private func hotKeyEventHandler(
  _ nextHandler: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
  GlobalHotkeyService.handleHotKeyEvent(event)
  return noErr
}
