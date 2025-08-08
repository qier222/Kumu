//
//  PreferencesWindow.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI

struct PreferencesWindow: View {
  @Environment(AppState.self) private var appState
  @State private var preferredColumn: NavigationSplitViewColumn = .detail
  @State private var navigationPath = NavigationPath()
  @State private var searchText: String = ""

  var body: some View {
    NavigationSplitView(preferredCompactColumn: $preferredColumn) {
      List {
        Section {
          ForEach(PreferenceTab.allCases, id: \.self) { tab in
            NavigationLink(value: tab) {
              Label(tab.title, systemImage: tab.icon)
            }
          }
        }
      }
      .listStyle(.sidebar)
      .navigationTitle("设置")
      .navigationDestination(for: PreferenceTab.self) { tab in
        NavigationStack(path: $navigationPath) {
          preferenceView(for: tab)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
    } detail: {
      NavigationStack(path: $navigationPath) {
        preferenceView(for: .appFilter)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
    .frame(width: 700, height: 480)
  }

  @ViewBuilder
  private func preferenceView(for tab: PreferenceTab) -> some View {
    switch tab {
    case .appFilter:
      AppFilterPreferencesView()
    case .general:
      GeneralPreferencesView()
    case .clipboard:
      ClipboardPreferencesView()
    case .advanced:
      AdvancedPreferencesView()
    }
  }
}

// MARK: - 偏好设置标签页枚举
enum PreferenceTab: String, CaseIterable, Hashable {
  case general = "general"
  case appFilter = "appFilter"
  case clipboard = "clipboard"
  case advanced = "advanced"

  var title: String {
    switch self {
    case .general:
      return "通用"
    case .appFilter:
      return "应用过滤"
    case .clipboard:
      return "剪贴板"
    case .advanced:
      return "高级"
    }
  }

  var icon: String {
    switch self {
    case .general:
      return "gearshape"
    case .appFilter:
      return "app.badge.checkmark"
    case .clipboard:
      return "clipboard"
    case .advanced:
      return "slider.horizontal.3"
    }
  }

  var subtitle: String {
    switch self {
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
