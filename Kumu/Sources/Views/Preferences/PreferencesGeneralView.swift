import Defaults
import LaunchAtLogin
import SwiftUI

struct PreferencesGeneralView: View {
  @Default(.showInMenuBar) private var showInMenuBar: Bool
  @Default(.playSound) private var playSound: Bool
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge
  @Default(.screenColorOutputFormat) private var screenColorOutputFormat: ColorFormat

  var body: some View {
    ScrollView {
      VStack(spacing: 16) {
        GroupBox(  // label:
        //   Text("程序坞").font(.system(size: 13, weight: .semibold)).padding(.bottom, 6)
        ) {
          VStack(spacing: 0) {
            HStack {
              Text(String(localized: "prefs.open_at_login"))
                .foregroundColor(.primary)

              Spacer()

              LaunchAtLogin.Toggle()
                .toggleStyle(SwitchToggleStyle())
                .controlSize(.mini)
                .labelsHidden()
            }.frame(height: 36)

            Divider()

            PreferenceToggleRow(
              title: String(localized: "prefs.show_in_menu_bar"), isOn: $showInMenuBar)

            Divider()

            PreferenceToggleRow(title: String(localized: "prefs.sound_effects"), isOn: $playSound)

            Divider()

            PreferenceSelectorRow(
              title: "屏幕取色保存格式",
              selection: $screenColorOutputFormat,
              options: ColorFormat.allCases
            ) { format in
              format.displayName
            }

            // SettingSelectorRow(
            //   title: "面板停靠位置",
            //   selection: $panelDockEdge,
            //   options: [.left, .right, .top, .bottom]
            // ) { edge in
            //   switch edge {
            //   case .left: "左侧"
            //   case .right: "右侧"
            //   case .top: "顶部"
            //   case .bottom: "底部"
            //   }
            // }
          }
          .padding(.horizontal, 5)
          .padding(.vertical, -5)
        }
      }
      .padding(.horizontal, 20)
    }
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
