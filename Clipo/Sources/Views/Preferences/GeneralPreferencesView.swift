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
