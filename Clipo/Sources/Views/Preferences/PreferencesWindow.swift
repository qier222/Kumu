//
//  PreferencesWindow.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import SwiftUI

struct PreferencesWindow: View {
  @Environment(AppState.self) private var appState
  @State private var selectedTab: PreferenceTab? = .general

  var body: some View {
    NavigationSplitView {
      List(selection: $selectedTab) {
        Section {
          ForEach(PreferenceTab.allCases, id: \.self) { tab in
            NavigationLink(value: tab) {
              Label {
                Text(tab.title)
              } icon: {
                Image(systemName: tab.icon)
                  .resizable()
                  .frame(width: 16, height: 16)
              }
              .foregroundColor(.primary)
            }
            .tag(tab)
          }
        }
      }
      .navigationTitle("设置")
      .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 200)
    } detail: {
      preferenceView(for: selectedTab ?? .general)
        .ignoresSafeArea(.container, edges: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .navigationSplitViewColumnWidth(.infinity)
    .frame(width: 800, height: 600)
  }

  @ViewBuilder
  private func preferenceView(for tab: PreferenceTab) -> some View {
    switch tab {
    case .general:
      GeneralPreferencesView()
    case .appFilter:
      AppFilterPreferencesView()
    case .shortcut:
      AppFilterPreferencesView()
    case .about:
      AppFilterPreferencesView()
    }
  }
}

enum PreferenceTab: String, CaseIterable, Hashable {
  case general = "general"
  case appFilter = "appFilter"
  case shortcut = "shortcut"
  case about = "about"

  var title: String {
    switch self {
    case .general:
      return "通用"
    // return "新发现"
    case .appFilter:
      return "忽略应用"
    case .shortcut:
      return "快捷键"
    case .about:
      return "关于"
    }
  }

  var icon: String {
    switch self {
    case .general:
      return "gearshape"
    // return "square.grid.2x2"
    case .appFilter:
      return "slash.circle"
    case .shortcut:
      return "command"
    case .about:
      return "info.circle"
    }
  }
}
