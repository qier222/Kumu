import Defaults
import LaunchAtLogin
import SwiftUI

struct PreferencesGeneralView: View {
    @ObservedObject private var l10n = L10n.shared
    @Default(.showInMenuBar) private var showInMenuBar: Bool
    @Default(.playSound) private var playSound: Bool
    @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge
    @Default(.screenColorOutputFormat) private var screenColorOutputFormat: ColorFormat

    var body: some View {
        Form {
            Section {
                Picker(l10n["language"], selection: $l10n.language) {
                    Text(l10n["system_language"]).tag("system")
                    Text("English").tag("en")
                    Text("Deutsch").tag("de")
                    Text("日本語").tag("ja")
                    Text("한국어").tag("ko")
                    Text("简体中文").tag("zh")
                }

                LaunchAtLogin.Toggle(l10n["prefs.open_at_login"])

                Toggle(l10n["prefs.show_in_menu_bar"], isOn: $showInMenuBar)

                Toggle(l10n["prefs.sound_effects"], isOn: $playSound)

                Picker(l10n["prefs.color_picker_output_format"], selection: $screenColorOutputFormat) {
                    ForEach(ColorFormat.allCases, id: \.self) { format in
                        Text(format.displayName).tag(format)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private extension ColorFormat {
    var displayName: String {
        switch self {
        case .hex:
            return "HEX"
        case .rgb:
            return "RGB"
        case .hsl:
            return "HSL"
        case .hwb:
            return "HWB"
        case .cmyk:
            return "CMYK"
        case .lab:
            return "Lab"
        case .lch:
            return "LCH"
        case .oklab:
            return "OKLab"
        case .oklch:
            return "OKLCH"
        }
    }
}
