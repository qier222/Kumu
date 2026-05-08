import Defaults
import Foundation

extension Defaults.Keys {
  static let showInMenuBar = Key<Bool>("showInMenuBar", default: true)
  static let playSound = Key<Bool>("playSound", default: true)
  static let saveRemoteClipboardContent = Key<Bool>("saveRemoteClipboardContent", default: true)
  static let historyRetentionDuration = Key<HistoryRetentionDuration>(
    "historyRetentionDuration", default: .oneYear)
  static let lastHistoryCleanupAt = Key<Date?>("lastHistoryCleanupAt", default: nil)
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

enum HistoryRetentionDuration: String, Codable, Hashable, CaseIterable, Sendable,
  Defaults.Serializable
{
  case oneDay
  case oneWeek
  case oneMonth
  case oneYear
  case forever

  func cutoffDate(referenceDate: Date = .now, calendar: Calendar = .current) -> Date? {
    switch self {
    case .oneDay:
      return calendar.date(byAdding: .day, value: -1, to: referenceDate)
    case .oneWeek:
      return calendar.date(byAdding: .day, value: -7, to: referenceDate)
    case .oneMonth:
      return calendar.date(byAdding: .month, value: -1, to: referenceDate)
    case .oneYear:
      return calendar.date(byAdding: .year, value: -1, to: referenceDate)
    case .forever:
      return nil
    }
  }
}

struct IgnoreApp: Codable, Hashable, Defaults.Serializable {
  let bundleId: String
  var name: String
}
