import Foundation

struct Constants {
  static let appName = "Clipo"
  static let bundleIdentifier = Bundle.main.bundleIdentifier ?? "com.getclipo.Clipo"
  static let appSupportURL = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask
  )
  .first!.appendingPathComponent(bundleIdentifier)
}
