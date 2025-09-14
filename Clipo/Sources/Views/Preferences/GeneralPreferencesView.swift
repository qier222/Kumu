import Defaults
import LaunchAtLogin
import SwiftUI

struct GeneralPreferencesView: View {
  @Default(.showInMenuBar) private var showInMenuBar: Bool
  @Default(.playSound) private var playSound: Bool
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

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

            SettingToggleRow(
              title: String(localized: "prefs.show_in_menu_bar"), isOn: $showInMenuBar)

            Divider()

            SettingToggleRow(title: String(localized: "prefs.sound_effects"), isOn: $playSound)

            // Divider()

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

#Preview {
  GeneralPreferencesView()
}
