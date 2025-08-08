//
//  PreferencesHeader.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI

struct PreferencesHeader: View {
  let selectedTab: PreferenceTab

  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: 2) {
        Text(selectedTab.title)
          .font(.title2)
          .fontWeight(.semibold)

        Text(headerSubtitle)
          .font(.caption)
          .foregroundColor(.secondary)
      }

      Spacer()
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 16)
    .background(Color(NSColor.windowBackgroundColor))
  }

  private var headerSubtitle: String {
    switch selectedTab {
    case .general:
      return "应用的基本设置"
    case .appFilter:
      return "管理被过滤的应用列表"
    case .clipboard:
      return "剪贴板监控和存储设置"
    case .advanced:
      return "高级功能和开发者选项"
    }
  }
}

#Preview {
  PreferencesHeader(selectedTab: .appFilter)
}
