//
//  GeneralPreferencesView.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI

struct GeneralPreferencesView: View {
  @AppStorage("launchAtLogin") private var launchAtLogin = false
  @AppStorage("showInMenuBar") private var showInMenuBar = true
  @AppStorage("hideOnLaunch") private var hideOnLaunch = false
  
  var body: some View {
    ScrollView {
      VStack(spacing: 20) {
        // 启动设置
        PreferenceSection(title: "启动") {
          VStack(spacing: 12) {
            Toggle("开机自动启动", isOn: $launchAtLogin)
            
            Toggle("启动时隐藏窗口", isOn: $hideOnLaunch)
            
            Toggle("在菜单栏显示图标", isOn: $showInMenuBar)
          }
        }
        
        // 应用信息
        PreferenceSection(title: "关于") {
          VStack(spacing: 8) {
            HStack {
              Text("版本:")
                .fontWeight(.medium)
              Spacer()
              Text("1.0.0")
                .foregroundColor(.secondary)
            }
            
            HStack {
              Text("构建号:")
                .fontWeight(.medium)
              Spacer()
              Text("2025.01.31")
                .foregroundColor(.secondary)
            }
            
            Divider()
            
            Button("检查更新") {
              // TODO: 实现检查更新功能
            }
            .buttonStyle(.bordered)
          }
        }
      }
      .padding(20)
    }
  }
}

#Preview {
  GeneralPreferencesView()
}
