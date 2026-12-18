import AppKit

struct FileIconProvider {
  private static let finderIconCache: NSCache<NSString, NSImage> = {
    let cache = NSCache<NSString, NSImage>()
    cache.countLimit = 192
    cache.totalCostLimit = 6 * 1024 * 1024
    return cache
  }()

  // 扩展名 -> SF Symbol 名（O(1) 查找）
  private static let extensionToSymbol: [String: String] = {
    let groups: [([String], String)] = [
      // 图片
      (["jpg", "jpeg", "png", "gif", "heic", "heif", "bmp", "webp", "tiff", "tif", "avif"], "photo"),
      // 电子书
      ([
        "pdf", "epub", "kepub", "mobi", "azw", "azw1", "azw3", "azw4", "kf8", "kfx", "ibooks",
        "ibooksbook",
      ], "book.closed"),
      // 文本
      (["txt", "md", "rtf"], "text.document"),
      // 富文本
      ([
        "doc", "docx", "xls", "xlsx", "ppt", "pptx",
        "odt", "odp", "ods", "odg", "odc", "odf",
      ], "richtext.page"),
      // 音频
      ([
        "mp3", "wav", "flac", "alac", "ape", "aiff", "aif", "aac", "m4a", "ogg", "oga", "wma",
        "pcm", "opus",
      ], "waveform"),
      // 视频
      (["mp4", "m4v", "mov", "webm", "mkv", "avi", "wmv", "flv", "mts", "m2ts"], "film"),
      // 压缩包
      ([
        "zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "tbz2", "xz", "txz", "7zip", "iso", "dmg",
        "xip",
      ], "zipper.page"),
      // 文件夹
      (["directory"], "folder"),
    ]
    var lookup: [String: String] = [:]
    lookup.reserveCapacity(96)
    for (extensions, symbol) in groups {
      for ext in extensions {
        lookup[ext] = symbol
      }
    }
    return lookup
  }()

  // fallback 图标
  private static let fallbackSymbol = "document"

  static func icon(for fileExtension: String?) -> String {
    guard let fileExtension, !fileExtension.isEmpty else {
      return fallbackSymbol
    }
    return extensionToSymbol[fileExtension.lowercased()] ?? fallbackSymbol
  }

  static func cachedFinderIcon(forPath path: String, size: CGFloat) -> NSImage? {
    let fileURL = FileUtils.normalizedFileURL(fromPath: path).standardizedFileURL
    let cacheKey = "\(fileURL.path)#\(Int(size))" as NSString
    return finderIconCache.object(forKey: cacheKey)
  }

  static func prefetchFinderIcon(forPath path: String, size: CGFloat) {
    guard cachedFinderIcon(forPath: path, size: size) == nil else {
      return
    }
    Task.detached(priority: .utility) {
      _ = finderIcon(forPath: path, size: size)
    }
  }

  static func clearCache() {
    finderIconCache.removeAllObjects()
  }

  static func finderIcon(forPath path: String, size: CGFloat) -> NSImage {
    let fileURL = FileUtils.normalizedFileURL(fromPath: path).standardizedFileURL
    let cacheKey = "\(fileURL.path)#\(Int(size))" as NSString

    if let cachedIcon = finderIconCache.object(forKey: cacheKey) {
      return cachedIcon
    }

    let workspaceIcon = NSWorkspace.shared.icon(forFile: fileURL.path)
    let icon = rasterizedIcon(from: workspaceIcon, logicalSize: size)
    finderIconCache.setObject(
      icon,
      forKey: cacheKey,
      cost: ImageCacheCost.decodedBytes(for: icon)
    )
    return icon
  }

  private static func rasterizedIcon(from source: NSImage, logicalSize: CGFloat) -> NSImage {
    let pixelSize = max(Int((logicalSize * 2).rounded(.up)), 16)
    var proposedRect = NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
    if let cgImage = source.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) {
      let targetWidth = min(cgImage.width, pixelSize)
      let targetHeight = min(cgImage.height, pixelSize)
      if cgImage.width <= pixelSize && cgImage.height <= pixelSize {
        return NSImage(cgImage: cgImage, size: NSSize(width: logicalSize, height: logicalSize))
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
          return NSImage(cgImage: scaled, size: NSSize(width: logicalSize, height: logicalSize))
        }
      }
    }

    let icon = (source.copy() as? NSImage) ?? source
    icon.size = NSSize(width: logicalSize, height: logicalSize)
    return icon
  }
}
