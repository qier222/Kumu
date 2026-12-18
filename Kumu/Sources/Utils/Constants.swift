import Foundation

struct Constants {
  static let appName = "Kumu"
  static let defaultBundleIdentifier = "com.0xtangerine.kumu"
  static let debugBundleIdentifier = "com.0xtangerine.kumu-debug"
  static let bundleIdentifier = Bundle.main.bundleIdentifier ?? defaultBundleIdentifier
  static let universalClipboardBundleIdentifier = "\(defaultBundleIdentifier).universal-clipboard"
  static let universalClipboardSourceName = "Universal Clipboard"
  static let githubRepositoryURL = URL(string: "https://github.com/qier222/Kumu")!
  static let githubReleasesURL = URL(string: "https://github.com/qier222/Kumu/releases")!
  static let defaultSparkleFeedURL = URL(
    string: "https://github.com/qier222/Kumu/releases/latest/download/appcast.xml")!
  static let feedbackURL = URL(string: "https://github.com/qier222/Kumu/issues")!

  static func loggerLabel(_ suffix: String) -> String {
    "\(bundleIdentifier).\(suffix)"
  }

  static let appSupportURL = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask
  )
  .first!.appendingPathComponent(bundleIdentifier)
}
