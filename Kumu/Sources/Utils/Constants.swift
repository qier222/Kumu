import Foundation

struct Constants {
  static let appName = "Kumu"
  static let defaultBundleIdentifier = "com.getkumu.kumu"
  static let bundleIdentifier = Bundle.main.bundleIdentifier ?? defaultBundleIdentifier
  static let websiteURL = URL(string: "https://trykumu.com")!
  static let supportEmail = "support@trykumu.com"
  static let supportEmailURL = URL(string: "mailto:\(supportEmail)")!
  static let sparkleFeedURL = URL(string: "https://trykumu.com/sparkle/updates.xml")!

  static func loggerLabel(_ suffix: String) -> String {
    "\(bundleIdentifier).\(suffix)"
  }

  static let appSupportURL = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask
  )
  .first!.appendingPathComponent(bundleIdentifier)
}
