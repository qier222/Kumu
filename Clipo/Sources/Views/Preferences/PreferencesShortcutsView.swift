import Defaults
import KeyboardShortcuts
import SwiftUI

struct PreferencesShortcutsView: View {

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        GroupBox {
          VStack(spacing: 0) {
            // Activate Clipo
            CustomShortcutRow(title: "Activate Clipo", shortcut: .activateClipo)
            Divider()
            // Next Space
            CustomShortcutRow(title: "Next Space", shortcut: .selectNextSpace)
            Divider()
            // Previous Space
            CustomShortcutRow(title: "Previous Space", shortcut: .selectPreviousSpace)

            ////////////////////////// Fixed shortcuts
            // Navigate between clips [up down left right]
            // Paste selected clip [enter]
            // Activate search [cmd+f]
            // Delete selected clip [delete]
            // Copy selected clip [cmd+c]
            // Close panel [esc]
          }
          .padding(.horizontal, 5)
          .padding(.vertical, -5)
        }
      }
      .padding(.horizontal, 20)

      // Add application button
      HStack {
        Spacer()
        Button {
          KeyboardShortcuts.Name.allCases.forEach {
            KeyboardShortcuts.reset($0)
          }
        } label: {
          Text("重置所有快捷键")
        }
      }.padding(.horizontal, 20)
    }
  }
}

extension KeyboardShortcuts.Name: CaseIterable {
  public static let allCases: [Self] = [
    .activateClipo,
    .selectNextSpace,
    .selectPreviousSpace,
  ]

  static let activateClipo = Self(
    "activateClipo", default: .init(.v, modifiers: [.command, .shift]))

  static let selectNextSpace = Self("nextSpace", default: .init(.rightArrow, modifiers: [.command]))

  static let selectPreviousSpace = Self(
    "previousSpace", default: .init(.leftArrow, modifiers: [.command]))
}

private struct CustomShortcutRow: View {
  let title: String
  let shortcut: KeyboardShortcuts.Name

  var body: some View {
    HStack {
      Text(title)
      Spacer()
      KeyboardShortcuts.Recorder(for: shortcut).controlSize(.small)
    }.frame(height: 36)
  }
}
