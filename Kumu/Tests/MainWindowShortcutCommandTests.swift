import AppKit
import Carbon.HIToolbox
import KeyboardShortcuts
import XCTest

@testable import Kumu

final class MainWindowShortcutCommandTests: XCTestCase {
  func testCommandRightArrowMatchesNextSpaceCommand() {
    let event = keyDownEvent(keyCode: kVK_RightArrow, modifiers: .command)
    let shortcuts = MainWindowShortcutSet(
      nextSpace: KeyboardShortcuts.Shortcut(.rightArrow, modifiers: .command),
      previousSpace: KeyboardShortcuts.Shortcut(.leftArrow, modifiers: .command)
    )

    XCTAssertEqual(MainWindowShortcutCommand.matching(event: event, shortcuts: shortcuts), .nextSpace)
  }

  func testCommandLeftArrowMatchesPreviousSpaceCommand() {
    let event = keyDownEvent(keyCode: kVK_LeftArrow, modifiers: .command)
    let shortcuts = MainWindowShortcutSet(
      nextSpace: KeyboardShortcuts.Shortcut(.rightArrow, modifiers: .command),
      previousSpace: KeyboardShortcuts.Shortcut(.leftArrow, modifiers: .command)
    )

    XCTAssertEqual(
      MainWindowShortcutCommand.matching(event: event, shortcuts: shortcuts), .previousSpace)
  }

  func testPlainRightArrowDoesNotMatchCommandRightSpaceCommand() {
    let event = keyDownEvent(keyCode: kVK_RightArrow, modifiers: [])
    let shortcuts = MainWindowShortcutSet(
      nextSpace: KeyboardShortcuts.Shortcut(.rightArrow, modifiers: .command),
      previousSpace: KeyboardShortcuts.Shortcut(.leftArrow, modifiers: .command)
    )

    XCTAssertNil(MainWindowShortcutCommand.matching(event: event, shortcuts: shortcuts))
  }

  private func keyDownEvent(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> NSEvent {
    NSEvent.keyEvent(
      with: .keyDown,
      location: .zero,
      modifierFlags: modifiers,
      timestamp: 0,
      windowNumber: 0,
      context: nil,
      characters: "",
      charactersIgnoringModifiers: "",
      isARepeat: false,
      keyCode: UInt16(keyCode)
    )!
  }
}
