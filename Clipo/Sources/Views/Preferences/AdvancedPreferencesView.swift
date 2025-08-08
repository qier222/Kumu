//
//  AdvancedPreferencesView.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI
import SwiftData

struct AdvancedPreferencesView: View {
  @Environment(\.modelContext) private var modelContext
  @AppStorage("enableDebugLogging") private var enableDebugLogging = false
  @AppStorage("enableBetaFeatures") private var enableBetaFeatures = false
  @State private var isShowingClearConfirmation = false
  
  var body: some View {
    ScrollView {
      VStack(spacing: 20) {
        // 调试设置
        PreferenceSection(title: "调试") {
          VStack(spacing: 12) {
            Toggle("启用调试日志", isOn: $enableDebugLogging)
            
            Toggle("启用测试功能", isOn: $enableBetaFeatures)
          }
        }
        
        // 数据管理
        PreferenceSection(title: "数据管理") {
          VStack(spacing: 12) {
            Button("清空所有剪贴板数据") {
              isShowingClearConfirmation = true
            }
            .buttonStyle(.bordered)
            .foregroundColor(.red)
            
            Button("导出数据") {
              // TODO: 实现数据导出功能
            }
            .buttonStyle(.bordered)
            
            Button("导入数据") {
              // TODO: 实现数据导入功能
            }
            .buttonStyle(.bordered)
          }
        }
        
        // 重置设置
        PreferenceSection(title: "重置") {
          VStack(spacing: 12) {
            Button("重置所有设置") {
              // TODO: 实现设置重置功能
            }
            .buttonStyle(.bordered)
            .foregroundColor(.orange)
          }
        }
      }
      .padding(20)
    }
    .alert("确认清空数据", isPresented: $isShowingClearConfirmation) {
      Button("取消", role: .cancel) { }
      Button("清空", role: .destructive) {
        clearAllData()
      }
    } message: {
      Text("此操作将删除所有剪贴板记录，且无法恢复。确定要继续吗？")
    }
  }
  
  private func clearAllData() {
    do {
      try modelContext.transaction {
        let clipRecords = try modelContext.fetch(FetchDescriptor<ClipRecord>())
        for record in clipRecords {
          modelContext.delete(record)
        }
        
        let filteredApps = try modelContext.fetch(FetchDescriptor<FilteredApp>())
        for app in filteredApps {
          modelContext.delete(app)
        }
      }
    } catch {
      print("清空数据失败: \(error)")
    }
  }
}

#Preview {
  AdvancedPreferencesView()
}
