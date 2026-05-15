import Foundation

struct Constants {
  static let appName = "Kumu"
  static let defaultBundleIdentifier = "com.0xtangerine.kumu"
  static let debugBundleIdentifier = "com.0xtangerine.kumu-debug"
  static let bundleIdentifier = Bundle.main.bundleIdentifier ?? defaultBundleIdentifier
  static let universalClipboardBundleIdentifier = "\(defaultBundleIdentifier).universal-clipboard"
  static let universalClipboardSourceName = "Universal Clipboard"
  static let websiteURL = URL(string: "https://kumu.0xtangerine.com")!
  static let supportEmail = "support@kumu.0xtangerine.com"
  static let supportEmailURL = URL(string: "mailto:\(supportEmail)")!
  static let privacyPolicyURL = URL(string: "https://kumu.0xtangerine.com/privacy-policy")!

  static func loggerLabel(_ suffix: String) -> String {
    "\(bundleIdentifier).\(suffix)"
  }

  static let appSupportURL = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask
  )
  .first!.appendingPathComponent(bundleIdentifier)
}
