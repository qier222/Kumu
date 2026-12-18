import Foundation

enum VideoThumbnailCache {
  private final class ThumbnailBox: NSObject {
    let data: Data

    init(data: Data) {
      self.data = data
    }
  }

  private static let thumbnailsByFileID: NSCache<NSUUID, ThumbnailBox> = {
    let cache = NSCache<NSUUID, ThumbnailBox>()
    cache.countLimit = 128
    cache.totalCostLimit = 16 * 1024 * 1024
    return cache
  }()

  static func clearCache() {
    thumbnailsByFileID.removeAllObjects()
  }

  static func thumbnail(for file: FileRecord) -> Data? {
    if let persistedThumbnail = file.videoThumbnail {
      storeThumbnail(persistedThumbnail, for: file.id)
      return persistedThumbnail
    }

    return thumbnail(for: file.id)
  }

  static func storeThumbnail(_ thumbnail: Data, for fileID: UUID) {
    thumbnailsByFileID.setObject(
      ThumbnailBox(data: thumbnail),
      forKey: fileID as NSUUID,
      cost: thumbnail.count
    )
  }

  private static func thumbnail(for fileID: UUID) -> Data? {
    thumbnailsByFileID.object(forKey: fileID as NSUUID)?.data
  }
}
