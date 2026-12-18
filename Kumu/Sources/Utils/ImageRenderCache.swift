import AppKit
import Foundation
import ImageIO

enum ImageCacheCost {
  private static let maximumReportedCost = 256 * 1024 * 1024

  static func decodedBytes(for image: NSImage) -> Int {
    let representationCost = image.representations.reduce(0) { current, representation in
      max(current, decodedBytes(width: representation.pixelsWide, height: representation.pixelsHigh))
    }
    let logicalCost = decodedBytes(
      width: Int(image.size.width.rounded(.up)),
      height: Int(image.size.height.rounded(.up))
    )
    return max(representationCost, logicalCost, 1)
  }

  static func decodedBytes(for image: CGImage) -> Int {
    clampedProduct(image.bytesPerRow, image.height)
  }

  private static func decodedBytes(width: Int, height: Int) -> Int {
    clampedProduct(clampedProduct(max(width, 1), max(height, 1)), 4)
  }

  private static func clampedProduct(_ lhs: Int, _ rhs: Int) -> Int {
    let (value, overflow) = lhs.multipliedReportingOverflow(by: rhs)
    return overflow ? maximumReportedCost : min(max(value, 1), maximumReportedCost)
  }
}

final class ImageRenderCache: @unchecked Sendable {
  static let shared = ImageRenderCache()

  private enum PrefetchPayload: Sendable {
    case data(Data)
    case fileURL(URL)
  }

  private struct PrefetchRequest: Sendable {
    let key: String
    let payload: PrefetchPayload
    let maxPixelSize: Int?
  }

  private let cache: NSCache<NSString, NSImage>
  private let prefetchLock = NSLock()
  private var scheduledPrefetchKeys: Set<String> = []
  private var pendingPrefetches: [PrefetchRequest] = []
  private var activePrefetchCount = 0
  private let maximumConcurrentPrefetches = 3
  private let maximumQueuedPrefetches = 32

  private init() {
    let cache = NSCache<NSString, NSImage>()
    cache.countLimit = 256
    cache.totalCostLimit = 24 * 1024 * 1024
    self.cache = cache
  }

  func cachedImage(forKey key: String) -> NSImage? {
    cache.object(forKey: key as NSString)
  }

  func image(forKey key: String, data: Data?, maxPixelSize: Int? = nil) -> NSImage? {
    guard let data else { return nil }

    let cacheKey = key as NSString
    if let cachedImage = cache.object(forKey: cacheKey) {
      return cachedImage
    }

    let interval = MainWindowPerformanceSignposts.signposter.beginInterval("Image Decode")
    defer {
      MainWindowPerformanceSignposts.signposter.endInterval("Image Decode", interval)
    }

    guard let decoded = Self.predecodedImage(data: data, maxPixelSize: maxPixelSize) else {
      return nil
    }

    cache.setObject(decoded.image, forKey: cacheKey, cost: decoded.cost)
    return decoded.image
  }

  func image(forKey key: String, filePath: String?, maxPixelSize: Int? = nil) -> NSImage? {
    guard let filePath, !filePath.isEmpty else { return nil }

    let cacheKey = key as NSString
    if let cachedImage = cache.object(forKey: cacheKey) {
      return cachedImage
    }

    let interval = MainWindowPerformanceSignposts.signposter.beginInterval("Image File Decode")
    defer {
      MainWindowPerformanceSignposts.signposter.endInterval("Image File Decode", interval)
    }

    guard
      let decoded = Self.predecodedImage(
        fileURL: URL(fileURLWithPath: filePath),
        maxPixelSize: maxPixelSize
      )
    else {
      return nil
    }

    cache.setObject(decoded.image, forKey: cacheKey, cost: decoded.cost)
    return decoded.image
  }

  func removeImage(forKey key: String) {
    cache.removeObject(forKey: key as NSString)
  }

  func clearCache() {
    cache.removeAllObjects()
    prefetchLock.lock()
    pendingPrefetches.removeAll()
    prefetchLock.unlock()
  }

  func cancelPrefetches(forKeys keys: [String]) {
    guard !keys.isEmpty else { return }
    let keySet = Set(keys)
    prefetchLock.lock()
    pendingPrefetches.removeAll { request in
      if keySet.contains(request.key) {
        scheduledPrefetchKeys.remove(request.key)
        return true
      }
      return false
    }
    prefetchLock.unlock()
  }

  func prefetchImage(forKey key: String, data: Data, maxPixelSize: Int? = nil) {
    enqueuePrefetch(PrefetchRequest(key: key, payload: .data(data), maxPixelSize: maxPixelSize))
  }

  func prefetchImage(forKey key: String, filePath: String?, maxPixelSize: Int? = nil) {
    guard let filePath, !filePath.isEmpty else {
      return
    }
    enqueuePrefetch(
      PrefetchRequest(
        key: key,
        payload: .fileURL(URL(fileURLWithPath: filePath)),
        maxPixelSize: maxPixelSize
      )
    )
  }

  private func enqueuePrefetch(_ request: PrefetchRequest) {
    guard cache.object(forKey: request.key as NSString) == nil else {
      return
    }

    let requestToStart: PrefetchRequest?
    prefetchLock.lock()
    if scheduledPrefetchKeys.contains(request.key) {
      requestToStart = nil
    } else if activePrefetchCount < maximumConcurrentPrefetches {
      scheduledPrefetchKeys.insert(request.key)
      activePrefetchCount += 1
      requestToStart = request
    } else if pendingPrefetches.count < maximumQueuedPrefetches {
      scheduledPrefetchKeys.insert(request.key)
      pendingPrefetches.append(request)
      requestToStart = nil
    } else {
      requestToStart = nil
    }
    prefetchLock.unlock()

    if let requestToStart {
      startPrefetch(requestToStart)
    }
  }

  private func startPrefetch(_ request: PrefetchRequest) {
    Task.detached(priority: .utility) { [weak self] in
      guard let self else { return }

      let interval = MainWindowPerformanceSignposts.signposter.beginInterval(
        "Image Prefetch Decode"
      )
      let decoded: (image: NSImage, cost: Int)?
      switch request.payload {
      case .data(let data):
        decoded = Self.predecodedImage(data: data, maxPixelSize: request.maxPixelSize)
      case .fileURL(let fileURL):
        decoded = Self.predecodedImage(fileURL: fileURL, maxPixelSize: request.maxPixelSize)
      }
      MainWindowPerformanceSignposts.signposter.endInterval(
        "Image Prefetch Decode",
        interval
      )

      if let decoded {
        self.cache.setObject(
          decoded.image,
          forKey: request.key as NSString,
          cost: decoded.cost
        )
      }
      self.finishPrefetch(forKey: request.key)
    }
  }

  private func finishPrefetch(forKey key: String) {
    let nextRequest: PrefetchRequest?
    prefetchLock.lock()
    scheduledPrefetchKeys.remove(key)
    if pendingPrefetches.isEmpty {
      activePrefetchCount = max(activePrefetchCount - 1, 0)
      nextRequest = nil
    } else {
      nextRequest = pendingPrefetches.removeFirst()
    }
    prefetchLock.unlock()

    if let nextRequest {
      startPrefetch(nextRequest)
    }
  }

  private static func predecodedImage(
    data: Data,
    maxPixelSize: Int? = nil
  ) -> (image: NSImage, cost: Int)? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
      return nil
    }
    return predecodedImage(source: source, maxPixelSize: maxPixelSize)
  }

  private static func predecodedImage(
    fileURL: URL,
    maxPixelSize: Int? = nil
  ) -> (image: NSImage, cost: Int)? {
    guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else {
      return nil
    }
    return predecodedImage(source: source, maxPixelSize: maxPixelSize)
  }

  private static func predecodedImage(
    source: CGImageSource,
    maxPixelSize: Int? = nil
  ) -> (image: NSImage, cost: Int)? {
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    let width = (properties?[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
    let height = (properties?[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
    let sourceMaximumPixelSize = max(width, height)
    let targetMaximumPixelSize: Int
    if let maxPixelSize, maxPixelSize > 0 {
      targetMaximumPixelSize =
        sourceMaximumPixelSize > 0 ? min(sourceMaximumPixelSize, maxPixelSize) : maxPixelSize
    } else {
      targetMaximumPixelSize = sourceMaximumPixelSize
    }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: max(targetMaximumPixelSize, 1),
      kCGImageSourceShouldCache: true,
      kCGImageSourceShouldCacheImmediately: true,
    ]
    let transformedImage = CGImageSourceCreateThumbnailAtIndex(
      source,
      0,
      options as CFDictionary
    )
    let fallbackOptions: CFDictionary = [
      kCGImageSourceShouldCache: true,
      kCGImageSourceShouldCacheImmediately: true,
    ] as CFDictionary
    guard
      let cgImage = transformedImage
        ?? CGImageSourceCreateImageAtIndex(source, 0, fallbackOptions)
    else {
      return nil
    }

    let size = NSSize(width: cgImage.width, height: cgImage.height)
    return (
      NSImage(cgImage: cgImage, size: size),
      ImageCacheCost.decodedBytes(for: cgImage)
    )
  }
}
