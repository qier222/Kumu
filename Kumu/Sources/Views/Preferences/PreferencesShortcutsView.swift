import KeyboardShortcuts
import SwiftUI

struct PreferencesShortcutsView: View {
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        Form {
            Section {
                CustomShortcutRow(
                    title: String(
                        format: L10n.shared["prefs.shortcut_activate_app"], Constants.appName
                    ),
                    shortcut: .activateApp
                )
                CustomShortcutRow(
                    title: L10n.shared["menu.pick_color"],
                    shortcut: .pickColorFromScreen
                )
                CustomShortcutRow(
                    title: L10n.shared["prefs.shortcut_next_space"],
                    shortcut: .selectNextSpace
                )
                CustomShortcutRow(
                    title: L10n.shared["prefs.shortcut_previous_space"],
                    shortcut: .selectPreviousSpace
                )

            } footer: {
                HStack {
                    Spacer()

                    Button {
                        for item in KeyboardShortcuts.Name.allCases {
                            KeyboardShortcuts.reset(item)
                        }
                    } label: {
                        Text(L10n.shared["prefs.shortcuts_reset_all"])
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .formStyle(.grouped)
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
        "activateApp", default: .init(.v, modifiers: [.command, .shift])
    )
    static let pickColorFromScreen = Self(
        "pickColorFromScreen", default: .init(.p, modifiers: [.command, .option])
    )

    static let selectNextSpace = Self("nextSpace", default: .init(.rightArrow, modifiers: [.command]))

    static let selectPreviousSpace = Self(
        "previousSpace", default: .init(.leftArrow, modifiers: [.command])
    )
}

struct CustomShortcutRow: View {
    let title: String
    let shortcut: KeyboardShortcuts.Name

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            KeyboardShortcuts.Recorder(for: shortcut).controlSize(.small)
        }
    }
}
