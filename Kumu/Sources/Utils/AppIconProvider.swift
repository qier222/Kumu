import AppKit

struct AppIconProvider {
  private static var cache: [String: NSImage] = [:]

  static func icon(forBundleId bundleId: String) -> NSImage? {
    if bundleId.isEmpty { return nil }
    if let cached = cache[bundleId] {
      return cached
    }

    guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else {
      return nil
    }

    let icon = NSWorkspace.shared.icon(forFile: appURL.path)
    icon.size = NSSize(width: 24, height: 24)
    cache[bundleId] = icon
    return icon
  }
}
