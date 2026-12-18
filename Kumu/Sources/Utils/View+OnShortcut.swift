import AppKit
import SwiftUI

// MARK: - 键盘快捷键系统

struct KeyboardShortcutListener: ViewModifier {
  let shortcuts: [KeyboardShortcut]

  @Environment(AppState.self) private var appState
  @State private var monitorController = MonitorController()

  func body(content: Content) -> some View {
    monitorController.shortcuts = shortcuts
    monitorController.appState = appState

    return content
      .onAppear {
        monitorController.installIfNeeded()
      }
      .onDisappear {
        monitorController.remove()
      }
  }

  private final class MonitorController {
    var shortcuts: [KeyboardShortcut] = []
    weak var appState: AppState?
    private var monitor: Any?

    deinit {
      remove()
    }

    func installIfNeeded() {
      guard monitor == nil else { return }

      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
        guard let self, let appState = self.appState else {
          return event
        }
        guard appState.actionsPopoverClipRecordID == nil else {
          return event
        }

        let isTextInputFocused =
          NSApp.keyWindow?.firstResponder?.conforms(to: NSTextInputClient.self) == true

        for shortcut in self.shortcuts {
          if shortcut.matches(event) {
            if isTextInputFocused
              && !shortcut.canRunWhenTextInputFocused(
                isDetailPopoverPresented: appState.isDetailPopoverPresented
              )
            {
              return event
            }

            shortcut.action()
            return nil  // 拦截事件（防止冒泡）
          }
        }
        return event
      }
    }

    func remove() {
      guard let monitor else { return }
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
  }
}

// MARK: - 键盘快捷键模型

struct KeyboardShortcut {
  let combo: String
  let key: String
  let modifiers: NSEvent.ModifierFlags
  let action: () -> Void

  func matches(_ event: NSEvent) -> Bool {
    // 仅比较核心快捷键修饰键，避免无修饰键监听误吞带 Command/Option/Control/Shift 的组合键。
    let relevantModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]
    let eventMods = event.modifierFlags.intersection(relevantModifiers)
    let expectedMods = modifiers.intersection(relevantModifiers)
    if eventMods != expectedMods { return false }

    let normalizedKey = key.trimmingCharacters(in: .whitespaces)

    // 先进行字符匹配以覆盖主键区 Return/Enter 与 Escape
    if normalizedKey == "Esc" || normalizedKey == "Escape" {
      if let scalars = event.charactersIgnoringModifiers?.unicodeScalars, let first = scalars.first
      {
        if first.value == 0x1B { return true }  // Esc 键
      }
      // 未匹配到字符时，继续尝试特殊按键（例如某些键盘映射）
    }
    if normalizedKey == "Return" || normalizedKey == "Enter" {
      if let scalars = event.charactersIgnoringModifiers?.unicodeScalars, let first = scalars.first
      {
        if first.value == 0x0D || first.value == 0x0A { return true }  // 回车换行
      }
      // 未匹配到字符时，继续尝试特殊按键（例如小键盘 Enter）
    }
    if normalizedKey == "Space" || normalizedKey == "Spacebar" {
      if let scalars = event.charactersIgnoringModifiers?.unicodeScalars, let first = scalars.first
      {
        if first.value == 0x20 { return true }  // 空格
      }
    }

    // 再尝试使用 specialKey 匹配，兼容方向键、小键盘 Enter 等
    if let expectedSpecial = Self.specialKeyMap[normalizedKey] {
      if event.specialKey == expectedSpecial { return true }
      // 特殊按键不匹配时，继续走字符匹配兜底
    }

    // 字符键：使用 charactersIgnoringModifiers，受输入源影响但在多数场景更直观
    guard let chars = event.charactersIgnoringModifiers?.lowercased() else { return false }
    return chars == normalizedKey.lowercased()
  }

  func canRunWhenTextInputFocused(isDetailPopoverPresented: Bool) -> Bool {
    guard isDetailPopoverPresented else {
      return false
    }

    return isArrowKey || isSpaceKey
  }

  private var isArrowKey: Bool {
    switch key.trimmingCharacters(in: .whitespaces) {
    case "←", "Left", "ArrowLeft",
      "→", "Right", "ArrowRight",
      "↑", "Up", "ArrowUp",
      "↓", "Down", "ArrowDown":
      return true
    default:
      return false
    }
  }

  private var isSpaceKey: Bool {
    switch key.trimmingCharacters(in: .whitespaces) {
    case "Space", "Spacebar":
      return true
    default:
      return false
    }
  }

  // 将用户可读的按键标识映射到 NSEvent.SpecialKey（使用完全限定名以避免类型解析问题）
  private static let specialKeyMap: [String: NSEvent.SpecialKey] = [
    "←": NSEvent.SpecialKey.leftArrow,
    "Left": NSEvent.SpecialKey.leftArrow,
    "ArrowLeft": NSEvent.SpecialKey.leftArrow,
    "→": NSEvent.SpecialKey.rightArrow,
    "Right": NSEvent.SpecialKey.rightArrow,
    "ArrowRight": NSEvent.SpecialKey.rightArrow,
    "↑": NSEvent.SpecialKey.upArrow,
    "Up": NSEvent.SpecialKey.upArrow,
    "ArrowUp": NSEvent.SpecialKey.upArrow,
    "↓": NSEvent.SpecialKey.downArrow,
    "Down": NSEvent.SpecialKey.downArrow,
    "ArrowDown": NSEvent.SpecialKey.downArrow,
    "Enter": NSEvent.SpecialKey.enter,
    // 删除键：主键区删除
    "Delete": NSEvent.SpecialKey.delete,
    "Backspace": NSEvent.SpecialKey.delete,
    // 导航类
    "Tab": NSEvent.SpecialKey.tab,
    "Home": NSEvent.SpecialKey.home,
    "End": NSEvent.SpecialKey.end,
    "PageUp": NSEvent.SpecialKey.pageUp,
    "PageDown": NSEvent.SpecialKey.pageDown,
  ]
}

// MARK: - View 扩展

extension View {
  func onShortcut(_ combo: String, perform action: @escaping () -> Void) -> some View {
    modifier(ShortcutModifier(combo: combo, action: action))
  }
}

// MARK: - 内部快捷键聚合

private struct ShortcutModifier: ViewModifier {
  let combo: String
  let action: () -> Void

  func body(content: Content) -> some View {
    let newShortcut = parse(combo, action: action)

    return
      content
      .modifier(KeyboardShortcutListener(shortcuts: [newShortcut]))
  }

  private func parse(_ combo: String, action: @escaping () -> Void) -> KeyboardShortcut {
    var modifiers: NSEvent.ModifierFlags = []
    var key = combo

    if combo.contains("⌘") {
      modifiers.insert(.command)
      key = key.replacingOccurrences(of: "⌘", with: "")
    }
    if combo.contains("⌥") {
      modifiers.insert(.option)
      key = key.replacingOccurrences(of: "⌥", with: "")
    }
    if combo.contains("⌃") {
      modifiers.insert(.control)
      key = key.replacingOccurrences(of: "⌃", with: "")
    }
    if combo.contains("⇧") {
      modifiers.insert(.shift)
      key = key.replacingOccurrences(of: "⇧", with: "")
    }

    key = key.trimmingCharacters(in: .whitespaces)

    return KeyboardShortcut(combo: combo, key: key, modifiers: modifiers, action: action)
  }
}

// MARK: - 快捷键堆叠环境

private struct ShortcutEnvironmentKey: EnvironmentKey {
  static let defaultValue: [KeyboardShortcut] = []
}

extension EnvironmentValues {
  var shortcuts: [KeyboardShortcut] {
    get { self[ShortcutEnvironmentKey.self] }
    set { self[ShortcutEnvironmentKey.self] = newValue }
  }
}
