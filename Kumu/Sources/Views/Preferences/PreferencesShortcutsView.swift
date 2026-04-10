import KeyboardShortcuts
import SwiftUI

struct PreferencesShortcutsView: View {

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        GroupBox {
          VStack(spacing: 0) {
            // Activate Kumu
            CustomShortcutRow(
              title: String(
                format: String(localized: "prefs.shortcut_activate_app"), Constants.appName),
              shortcut: .activateApp)
            Divider()
            // Pick Color
            CustomShortcutRow(
              title: "屏幕取色",
              shortcut: .pickColorFromScreen)
            Divider()
            // Next Space
            CustomShortcutRow(
              title: String(localized: "prefs.shortcut_next_space"),
              shortcut: .selectNextSpace)
            Divider()
            // Previous Space
            CustomShortcutRow(
              title: String(localized: "prefs.shortcut_previous_space"),
              shortcut: .selectPreviousSpace)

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
          Text(String(localized: "prefs.shortcuts_reset_all"))
        }
      }.padding(.horizontal, 20)
    }
  }
}

extension KeyboardShortcuts.Name: CaseIterable {
  public static let allCases: [Self] = [
    .activateApp,
    .pickColorFromScreen,
    .selectNextSpace,
    .selectPreviousSpace,
  ]

  static let activateApp = Self(
    "activateApp", default: .init(.v, modifiers: [.command, .shift]))
  static let pickColorFromScreen = Self(
    "pickColorFromScreen", default: .init(.p, modifiers: [.command, .option]))

  static let selectNextSpace = Self("nextSpace", default: .init(.rightArrow, modifiers: [.command]))

  static let selectPreviousSpace = Self(
    "previousSpace", default: .init(.leftArrow, modifiers: [.command]))
}

struct CustomShortcutRow: View {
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
