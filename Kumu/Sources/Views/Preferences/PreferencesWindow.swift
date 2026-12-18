import SwiftUI

struct PreferencesWindow: View {
  @Environment(AppState.self) private var appState
  @ObservedObject private var l10n = L10n.shared

  var body: some View {
    NavigationSplitView {
      List(selection: selectedTabBinding) {
        Section {
          ForEach(PreferenceTab.allCases, id: \.self) { tab in
            PreferencesSidebarRow(tab: tab)
              .tag(tab)
          }
        }
      }
      .listStyle(.sidebar)
      .navigationSplitViewColumnWidth(200)
    } detail: {
      preferenceView(for: appState.selectedPreferenceTab)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(appState.selectedPreferenceTab.title)
    }
    .navigationSplitViewColumnWidth(.infinity)
    .toolbar(removing: .sidebarToggle)
    .frame(width: 660, height: 490)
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
    case .catCompanion:
      PreferencesCatCompanionView()
    case .ignoreRules:
      PreferencesIgnoreRulesView()
    case .shortcuts:
      PreferencesShortcutsView()
    case .friends:
      PreferencesFriendsView()
    case .about:
      PreferencesAboutView()
    }
  }
}

enum PreferenceTab: String, CaseIterable, Hashable {
  case general = "general"
  case ignoreRules = "ignoreRules"
  case shortcuts = "shortcut"
  case catCompanion = "catCompanion"
  case friends = "friends"
  case about = "about"

  var title: String {
    switch self {
    case .general:
      return L10n.shared["prefs.general"]
    case .catCompanion:
      return L10n.shared["prefs.cat_companion"]
    case .ignoreRules:
      return L10n.shared["prefs.ignore_rules"]
    case .shortcuts:
      return L10n.shared["prefs.shortcuts"]
    case .friends:
      return L10n.shared["prefs.friends"]
    case .about:
      return String(format: L10n.shared["general.about_app"], Constants.appName)
    }
  }

  var icon: String {
    switch self {
    case .general:
      return "gearshape.fill"
    case .catCompanion:
      return "pawprint.fill"
    case .ignoreRules:
      return "slash.circle.fill"
    case .shortcuts:
      return "command.circle.fill"
    case .friends:
      return "heart.fill"
    case .about:
      return "info.circle.fill"
    }
  }

  var color: Color {
    switch self {
    case .general:
      return .gray
    case .catCompanion:
      return .pink
    case .ignoreRules:
      return .orange
    case .shortcuts:
      return .indigo
    case .friends:
      return .pink
    case .about:
      return .green
    }
  }
}

private struct PreferencesSidebarRow: View {
  @ObservedObject private var l10n = L10n.shared
  let tab: PreferenceTab

  var body: some View {
    Label {
      Text(tab.title)
        .font(.system(size: 13))
        .padding(.leading, 2)
    } icon: {
      ZStack {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(tab.color.gradient)
          .frame(width: 24, height: 24)
        Image(systemName: tab.icon)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.white)
      }
    }
  }
}
