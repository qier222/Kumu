import AppKit
import Foundation

struct LinkFaviconFileStorage {
  static let shared = LinkFaviconFileStorage()

  private let rootDirectory: URL
  private let fileManager: FileManager

  init(
    rootDirectory: URL = Constants.appSupportURL.appendingPathComponent(
      "LinkFavicons", isDirectory: true),
    fileManager: FileManager = .default
  ) {
    self.rootDirectory = rootDirectory
    self.fileManager = fileManager

    try? fileManager.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
  }

  func saveFavicon(_ image: NSImage, for id: UUID) -> String? {
    let directoryURL = assetDirectory(for: id)
    let fileURL = directoryURL.appendingPathComponent("favicon.png")

    guard let pngData = pngData(for: image) else {
      return nil
    }

    do {
      try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
      try pngData.write(to: fileURL, options: .atomic)
      return fileURL.path
    } catch {
      return nil
    }
  }

  private static let faviconMaxPixelSize = 32

  func cachedFavicon(path: String) -> NSImage? {
    ImageRenderCache.shared.cachedImage(forKey: faviconCacheKey(path: path))
  }

  func loadFavicon(path: String) -> NSImage? {
    ImageRenderCache.shared.image(
      forKey: faviconCacheKey(path: path),
      filePath: path,
      maxPixelSize: Self.faviconMaxPixelSize
    )
  }

  func prefetchFavicon(path: String) {
    ImageRenderCache.shared.prefetchImage(
      forKey: faviconCacheKey(path: path),
      filePath: path,
      maxPixelSize: Self.faviconMaxPixelSize
    )
  }

  func deleteFavicon(for id: UUID) {
    let directoryURL = assetDirectory(for: id)
    ImageRenderCache.shared.removeImage(
      forKey: faviconCacheKey(path: directoryURL.appendingPathComponent("favicon.png").path)
    )

    guard fileManager.fileExists(atPath: directoryURL.path) else {
      return
    }

    try? fileManager.removeItem(at: directoryURL)
  }

  private func assetDirectory(for id: UUID) -> URL {
    rootDirectory.appendingPathComponent(id.uuidString, isDirectory: true)
  }

  private func faviconCacheKey(path: String) -> String {
    "link-favicon-file:\(path)"
  }

  private func pngData(for image: NSImage) -> Data? {
    guard let tiffData = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData)
    else {
      return nil
    }

    return bitmap.representation(using: .png, properties: [:])
  }
}
