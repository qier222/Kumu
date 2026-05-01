import AppKit
import SwiftUI

// MARK: - Keyboard Shortcut System

struct KeyboardShortcutListener: ViewModifier {
  let shortcuts: [KeyboardShortcut]

  @Environment(AppState.self) private var appState
  @State private var monitor: Any?

  func body(content: Content) -> some View {
    content
      .onAppear {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
          guard appState.actionsPopoverClipRecordID == nil else {
            return event
          }

          // 输入框聚焦时跳过
          if let responder = NSApp.keyWindow?.firstResponder,
            responder.conforms(to: NSTextInputClient.self)
          {
            return event
          }

          for shortcut in shortcuts {
            if shortcut.matches(event) {
              shortcut.action()
              return nil  // 拦截事件（防止冒泡）
            }
          }
          return event
        }
      }
      .onDisappear {
        if let monitor = monitor {
          NSEvent.removeMonitor(monitor)
        }
      }
  }
}

// MARK: - Keyboard Shortcut Model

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
        if first.value == 0x1B { return true }  // ESC
      }
      // 未匹配到字符，继续尝试 specialKey（例如某些键盘映射）
    }
    if normalizedKey == "Return" || normalizedKey == "Enter" {
      if let scalars = event.charactersIgnoringModifiers?.unicodeScalars, let first = scalars.first
      {
        if first.value == 0x0D || first.value == 0x0A { return true }  // CR 或 LF
      }
      // 未匹配到字符，继续尝试 specialKey（例如小键盘 Enter）
    }

    // 再尝试使用 specialKey 匹配，兼容方向键、小键盘 Enter 等
    if let expectedSpecial = Self.specialKeyMap[normalizedKey] {
      if event.specialKey == expectedSpecial { return true }
      // specialKey 不匹配则继续走字符匹配兜底
    }

    // 字符键：使用 charactersIgnoringModifiers，受输入源影响但在多数场景更直观
    guard let chars = event.charactersIgnoringModifiers?.lowercased() else { return false }
    return chars == normalizedKey.lowercased()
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

// MARK: - View Extension

extension View {
  func onShortcut(_ combo: String, perform action: @escaping () -> Void) -> some View {
    modifier(ShortcutModifier(combo: combo, action: action))
  }
}

// MARK: - Internal shortcut modifier aggregator

private struct ShortcutModifier: ViewModifier {
  let combo: String
  let action: () -> Void
  @Environment(\.shortcuts) private var existingShortcuts

  func body(content: Content) -> some View {
    let newShortcut = parse(combo, action: action)
    let combined = existingShortcuts + [newShortcut]

    return
      content
      .environment(\.shortcuts, combined)
      .modifier(KeyboardShortcutListener(shortcuts: combined))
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

// MARK: - Environment for stacking multiple shortcuts

private struct ShortcutEnvironmentKey: EnvironmentKey {
  static let defaultValue: [KeyboardShortcut] = []
}

extension EnvironmentValues {
  var shortcuts: [KeyboardShortcut] {
    get { self[ShortcutEnvironmentKey.self] }
    set { self[ShortcutEnvironmentKey.self] = newValue }
  }
}
