import SwiftUI

struct Person: Identifiable {
  let id = UUID()
  let name: String
  let phoneNumber: String
}

struct GeneralPreferencesView: View {
  @AppStorage(Preferences.launchAtLogin) private var launchAtLogin: Bool
  @AppStorage(Preferences.showInMenuBar) private var showInMenuBar: Bool
  @AppStorage(Preferences.playSound) private var playSound: Bool
  @AppStorage(Preferences.panelDockEdge) private var panelDockEdge: PanelDockEdge

  var body: some View {

    ScrollView {
      VStack(spacing: 16) {
        GroupBox(  // label:
        //   Text("程序坞").font(.system(size: 13, weight: .semibold)).padding(.bottom, 6)
        ) {
          VStack(spacing: 0) {
            SettingToggleRow(title: "随系统启动", isOn: $launchAtLogin)
            Divider()
            SettingToggleRow(title: "显示在菜单栏", isOn: $showInMenuBar)
            Divider()
            SettingToggleRow(title: "音效", isOn: $playSound)
            Divider()
            SettingSelectorRow(
              title: "面板停靠位置",
              selection: $panelDockEdge,
              options: [.left, .right, .top, .bottom]
            ) { edge in
              switch edge {
              case .left: "左侧"
              case .right: "右侧"
              case .top: "顶部"
              case .bottom: "底部"
              }
            }
          }
          .padding(.horizontal, 5)
          .padding(.vertical, -5)
        }
      }
      .padding(20)
    }
  }
}

#Preview {
  GeneralPreferencesView()
}
