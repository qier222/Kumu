//
//  PreferencesSidebar.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI

struct PreferencesSidebar: View {
  @Binding var selectedTab: PreferenceTab

  var body: some View {
    VStack(spacing: 0) {
      // 顶部空间
      Color.clear
        .frame(height: 1)

      // 导航按钮
      VStack(spacing: 2) {
        ForEach(PreferenceTab.allCases, id: \.rawValue) { tab in
          PreferenceSidebarButton(
            tab: tab,
            isSelected: selectedTab == tab
          ) {
            selectedTab = tab
          }
        }
      }
      .padding(.horizontal, 8)
      .padding(.top, 12)

      Spacer()
    }
    .background(Color(NSColor.controlBackgroundColor))
  }
}

struct PreferenceSidebarButton: View {
  let tab: PreferenceTab
  let isSelected: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Image(systemName: tab.icon)
          .font(.system(size: 14, weight: .medium))
          .foregroundColor(isSelected ? .white : .primary)
          .frame(width: 16)

        Text(tab.title)
          .font(.system(size: 13, weight: .medium))
          .foregroundColor(isSelected ? .white : .primary)

        Spacer()
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(
        RoundedRectangle(cornerRadius: 6)
          .fill(isSelected ? Color.accentColor : Color.clear)
      )
    }
    .buttonStyle(.plain)
  }
}

#Preview {
  PreferencesSidebar(selectedTab: .constant(.appFilter))
    .frame(width: 200, height: 400)
}
