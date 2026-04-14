import SwiftUI

struct PreferencesWindow: View {
  @Environment(AppState.self) private var appState

  var body: some View {
    NavigationSplitView {
      List(selection: selectedTabBinding) {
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
      .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 200)
    } detail: {
      preferenceView(for: appState.selectedPreferenceTab)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(appState.selectedPreferenceTab.title)
    }
    .navigationSplitViewColumnWidth(.infinity)
    .frame(width: 720, height: 600)
  }

  private var selectedTabBinding: Binding<PreferenceTab?> {
    Binding(
      get: { appState.selectedPreferenceTab },
      set: { appState.selectedPreferenceTab = $0 ?? .general }
    )
  }

  @ViewBuilder
  private func preferenceView(for tab: PreferenceTab) -> some View {
    switch tab {
    case .general:
      PreferencesGeneralView()
    case .ignoreRules:
      PreferencesIgnoreRulesView()
    case .shortcuts:
      PreferencesShortcutsView()
    case .about:
      PreferencesAboutView()
    }
  }
}

enum PreferenceTab: String, CaseIterable, Hashable {
  case general = "general"
  case ignoreRules = "ignoreRules"
  case shortcuts = "shortcut"
  case about = "about"

  var title: String {
    switch self {
    case .general:
      return String(localized: "prefs.general")
    case .ignoreRules:
      return String(localized: "prefs.ignore_rules")
    case .shortcuts:
      return String(localized: "prefs.shortcuts")
    case .about:
      return String(format: String(localized: "general.about_app"), Constants.appName)
    }
  }

  var icon: String {
    switch self {
    case .general:
      return "gearshape"
    case .ignoreRules:
      return "slash.circle"
    case .shortcuts:
      return "command.square"
    case .about:
      return "info.circle"
    }
  }
}
