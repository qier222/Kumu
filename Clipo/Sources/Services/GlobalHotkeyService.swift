import Carbon.HIToolbox
import Logging
import SwiftData

final class GlobalHotkeyService {
  private static let logger = Logger(label: "com.getclipo.hotkey")
  private static var eventHandlerRef: EventHandlerRef?
  private static var hotKeyRef: EventHotKeyRef?
  private static let hotKeySignature: OSType = OSType(0x434C_504F)  // 'CLPO'
  private static let hotKeyId: UInt32 = 1

  init() {
    registerToggleHotkey()
  }

  func registerToggleHotkey() {
    unregister()

    var eventSpec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard),
      eventKind: UInt32(kEventHotKeyPressed)
    )

    let installStatus = InstallEventHandler(
      GetApplicationEventTarget(),
      clipoGlobalHotkeyHandler,
      1,
      &eventSpec,
      nil,
      &Self.eventHandlerRef
    )
    if installStatus != noErr {
      Self.logger.error("❌ 安装热键事件处理器失败: \(installStatus)")
    }

    let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.hotKeyId)
    let modifiers: UInt32 = UInt32(cmdKey) | UInt32(shiftKey)
    let registerStatus = RegisterEventHotKey(
      UInt32(kVK_ANSI_V),
      modifiers,
      hotKeyID,
      GetApplicationEventTarget(),
      0,
      &Self.hotKeyRef
    )
    if registerStatus == noErr {
      Self.logger.info("⌨️ 已注册系统级热键 Cmd+Shift+V")
    } else {
      Self.logger.error("❌ 注册系统级热键失败: \(registerStatus)")
    }
  }

  func unregister() {
    if let ref = Self.hotKeyRef {
      UnregisterEventHotKey(ref)
      Self.hotKeyRef = nil
      Self.logger.info("🧹 已注销系统级热键")
    }
    if let handler = Self.eventHandlerRef {
      RemoveEventHandler(handler)
      Self.eventHandlerRef = nil
    }
  }

  static func handleHotKeyEvent(_ event: EventRef?) {
    guard let event else { return }

    var receivedID = EventHotKeyID()
    let status = GetEventParameter(
      event,
      EventParamName(kEventParamDirectObject),
      EventParamType(typeEventHotKeyID),
      nil,
      MemoryLayout<EventHotKeyID>.size,
      nil,
      &receivedID
    )

    if status == noErr,
      receivedID.signature == Self.hotKeySignature,
      receivedID.id == Self.hotKeyId
    {
      Self.logger.debug("🔑 系统级热键触发 Cmd+Shift+V")
      Services.shared.mainWindowManager.toggle()
    }
  }
}

private func clipoGlobalHotkeyHandler(
  _ nextHandler: EventHandlerCallRef?,
  _ event: EventRef?,
  _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
  GlobalHotkeyService.handleHotKeyEvent(event)
  return noErr
}
