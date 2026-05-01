import AppKit

struct AppIconProvider {
  private static let universalClipboardIconName = "UniversalClipboardIcon"
  private static let universalClipboardIconExtension = "icns"
  private static var cache: [String: NSImage] = [:]

  static func icon(forBundleId bundleId: String) -> NSImage? {
    if bundleId.isEmpty { return nil }
    if let cached = cache[bundleId] {
      return cached
    }

    if bundleId == Constants.universalClipboardBundleIdentifier {
      guard
        let iconURL = Bundle.main.url(
          forResource: universalClipboardIconName,
          withExtension: universalClipboardIconExtension
        ),
        let icon = NSImage(contentsOf: iconURL)
      else {
        return nil
      }
      cache[bundleId] = icon
      return icon
    }

    guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else {
      return nil
    }

    let icon = NSWorkspace.shared.icon(forFile: appURL.path)
    cache[bundleId] = icon
    return icon
  }
}
