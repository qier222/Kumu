//
//  ClipboardPreferencesView.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI

struct ClipboardPreferencesView: View {
  @Environment(AppState.self) private var appState
  @AppStorage("maxClipboardItems") private var maxClipboardItems = 1000
  @AppStorage("enableImageCapture") private var enableImageCapture = true
  @AppStorage("enableFileCapture") private var enableFileCapture = false
  @AppStorage("monitoringInterval") private var monitoringInterval = 0.5

  var body: some View {
    ScrollView {
      VStack(spacing: 20) {
        // 监控设置
        PreferenceSection(title: "监控设置") {
          VStack(spacing: 12) {
            HStack {
              Text("监控间隔:")
                .fontWeight(.medium)
              Spacer()
              Text("\(monitoringInterval, specifier: "%.1f") 秒")
                .foregroundColor(.secondary)
            }

            Slider(value: $monitoringInterval, in: 0.1...2.0, step: 0.1)
              .accentColor(.blue)
          }
        }

        // 存储设置
        PreferenceSection(title: "存储设置") {
          VStack(spacing: 12) {
            HStack {
              Text("最大记录数:")
                .fontWeight(.medium)
              Spacer()
              Text("\(maxClipboardItems)")
                .foregroundColor(.secondary)
            }

            Slider(
              value: Binding(
                get: { Double(maxClipboardItems) },
                set: { maxClipboardItems = Int($0) }
              ), in: 100...5000, step: 100
            )
            .accentColor(.blue)

            Divider()

            Toggle("捕获图片", isOn: $enableImageCapture)

            Toggle("捕获文件", isOn: $enableFileCapture)
          }
        }

        // 权限状态
        PreferenceSection(title: "权限状态") {
          VStack(spacing: 12) {
            HStack {
              Text("辅助功能权限:")
                .fontWeight(.medium)
              Spacer()

              HStack(spacing: 6) {
                Circle()
                  .fill(appState.pasteService.checkAccessibilityPermission() ? .green : .red)
                  .frame(width: 8, height: 8)

                Text(appState.pasteService.checkAccessibilityPermission() ? "已授权" : "未授权")
                  .font(.caption)
                  .foregroundColor(.secondary)
              }
            }

            if !appState.pasteService.checkAccessibilityPermission() {
              Button("请求辅助功能权限") {
                appState.pasteService.requestAccessibilityPermission()
              }
              .buttonStyle(.bordered)
            }
          }
        }
      }
      .padding(20)
    }
  }
}
