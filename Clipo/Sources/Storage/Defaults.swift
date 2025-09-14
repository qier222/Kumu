import Defaults

extension Defaults.Keys {
  static let showInMenuBar = Key<Bool>("showInMenuBar", default: true)
  static let playSound = Key<Bool>("playSound", default: true)
  static let panelDockEdge = Key<PanelDockEdge>("panelDockEdge", default: .bottom)
  static let filteredApps = Key<[FilteredApp]>(
    "filteredApps",
    default: [
      FilteredApp(bundleId: "com.1password.1password", name: "1Password"),
      FilteredApp(bundleId: "com.apple.Passwords", name: "Passwords"),
    ])
  static let hasSeededSampleData = Key<Bool>("hasSeededSampleData", default: false)
  static let appLanguage = Key<String>("appLanguage", default: "auto")
}

enum PanelDockEdge: String, Codable, Hashable, Defaults.Serializable {
  case top
  case bottom
  case left
  case right
}

struct FilteredApp: Codable, Hashable, Defaults.Serializable {
  let bundleId: String
  var name: String
}
