import Defaults

extension Defaults.Keys {
  static let showInMenuBar = Key<Bool>("showInMenuBar", default: true)
  static let playSound = Key<Bool>("playSound", default: true)
  static let saveRemoteClipboardContent = Key<Bool>("saveRemoteClipboardContent", default: true)
  static let panelDockEdge = Key<PanelDockEdge>("panelDockEdge", default: .bottom)
  static let screenColorOutputFormat = Key<ColorFormat>(
    "screenColorOutputFormat", default: .hex)
  static let ignoreApps = Key<[IgnoreApp]>(
    "ignoreApps",
    default: [
      IgnoreApp(bundleId: "com.1password.1password", name: "1Password"),
      IgnoreApp(bundleId: "com.apple.Passwords", name: "Passwords"),
    ])
  static let hasSeededSampleData = Key<Bool>("hasSeededSampleData", default: false)
  static let appLanguage = Key<String>("appLanguage", default: "system")
}

enum PanelDockEdge: String, Codable, Hashable, Defaults.Serializable {
  case top
  case bottom
  case left
  case right
}

extension ColorFormat: Defaults.Serializable {}

struct IgnoreApp: Codable, Hashable, Defaults.Serializable {
  let bundleId: String
  var name: String
}
