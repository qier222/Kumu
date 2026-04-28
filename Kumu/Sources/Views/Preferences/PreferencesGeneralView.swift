import Defaults
import LaunchAtLogin
import SwiftUI

struct PreferencesGeneralView: View {
    @Default(.showInMenuBar) private var showInMenuBar: Bool
    @Default(.playSound) private var playSound: Bool
    @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge
    @Default(.screenColorOutputFormat) private var screenColorOutputFormat: ColorFormat

    var body: some View {
        Form {
            Section {
                LaunchAtLogin.Toggle(String(localized: "prefs.open_at_login"))

                Toggle(String(localized: "prefs.show_in_menu_bar"), isOn: $showInMenuBar)

                Toggle(String(localized: "prefs.sound_effects"), isOn: $playSound)

                Picker("屏幕取色保存格式", selection: $screenColorOutputFormat) {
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
