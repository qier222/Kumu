import AppKit

struct AppIconProvider {
  private final class MissingIconEntry: NSObject {
    let expiresAt: Date

    init(expiresAt: Date) {
      self.expiresAt = expiresAt
    }
  }

  private static let universalClipboardIconName = "UniversalClipboardIcon"
  private static let universalClipboardIconExtension = "icns"
  private static let negativeCacheDuration: TimeInterval = 60
  private static let rasterizedLogicalSize: CGFloat = 36
  private static let rasterizedPixelSize = 72
  private static let cache: NSCache<NSString, NSImage> = {
    let cache = NSCache<NSString, NSImage>()
    cache.countLimit = 128
    cache.totalCostLimit = 4 * 1024 * 1024
    return cache
  }()
  private static let missingIconCache: NSCache<NSString, MissingIconEntry> = {
    let cache = NSCache<NSString, MissingIconEntry>()
    cache.countLimit = 256
    return cache
  }()

  static func cachedIcon(forBundleId bundleId: String) -> NSImage? {
    guard !bundleId.isEmpty else { return nil }
    return cache.object(forKey: bundleId as NSString)
  }

  static func hasMissingCacheEntry(forBundleId bundleId: String) -> Bool {
    guard !bundleId.isEmpty else { return true }
    let cacheKey = bundleId as NSString
    if let missingEntry = missingIconCache.object(forKey: cacheKey) {
      if missingEntry.expiresAt > .now {
        return true
      }
      missingIconCache.removeObject(forKey: cacheKey)
    }
    return false
  }

  static func prefetchIcon(forBundleId bundleId: String) {
    guard !bundleId.isEmpty,
      cachedIcon(forBundleId: bundleId) == nil,
      !hasMissingCacheEntry(forBundleId: bundleId)
    else {
      return
    }
    Task.detached(priority: .utility) {
      _ = icon(forBundleId: bundleId)
    }
  }

  static func clearCache() {
    cache.removeAllObjects()
  }

  static func icon(forBundleId bundleId: String) -> NSImage? {
    if bundleId.isEmpty { return nil }
    let cacheKey = bundleId as NSString
    if let cached = cache.object(forKey: cacheKey) {
      return cached
    }
    if let missingEntry = missingIconCache.object(forKey: cacheKey) {
      if missingEntry.expiresAt > .now {
        return nil
      }
      missingIconCache.removeObject(forKey: cacheKey)
    }

    if bundleId == Constants.universalClipboardBundleIdentifier {
      guard
        let iconURL = Bundle.main.url(
          forResource: universalClipboardIconName,
          withExtension: universalClipboardIconExtension
        ),
        let icon = NSImage(contentsOf: iconURL)
      else {
        cacheMissingIcon(forKey: cacheKey)
        return nil
      }
      let compactIcon = rasterizedIcon(from: icon)
      cacheIcon(compactIcon, forKey: cacheKey)
      return compactIcon
    }

    guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else {
      cacheMissingIcon(forKey: cacheKey)
      return nil
    }

    let icon = rasterizedIcon(from: NSWorkspace.shared.icon(forFile: appURL.path))
    cacheIcon(icon, forKey: cacheKey)
    return icon
  }

  private static func rasterizedIcon(from source: NSImage) -> NSImage {
    let pixelSize = rasterizedPixelSize
    var proposedRect = NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
    if let cgImage = source.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) {
      let targetWidth = min(cgImage.width, pixelSize)
      let targetHeight = min(cgImage.height, pixelSize)
      if cgImage.width <= pixelSize && cgImage.height <= pixelSize {
        return NSImage(
          cgImage: cgImage,
          size: NSSize(width: rasterizedLogicalSize, height: rasterizedLogicalSize)
        )
      }
      if let context = CGContext(
        data: nil,
        width: targetWidth,
        height: targetHeight,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ) {
        context.interpolationQuality = .high
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
        if let scaled = context.makeImage() {
          return NSImage(
            cgImage: scaled,
            size: NSSize(width: rasterizedLogicalSize, height: rasterizedLogicalSize)
          )
        }
      }
    }
    return source
  }

  private static func cacheIcon(_ icon: NSImage, forKey key: NSString) {
    missingIconCache.removeObject(forKey: key)
    cache.setObject(icon, forKey: key, cost: ImageCacheCost.decodedBytes(for: icon))
  }

  private static func cacheMissingIcon(forKey key: NSString) {
    missingIconCache.setObject(
      MissingIconEntry(expiresAt: .now.addingTimeInterval(negativeCacheDuration)),
      forKey: key
    )
  }
}
