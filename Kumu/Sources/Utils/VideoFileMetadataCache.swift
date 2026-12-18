import Foundation

enum VideoFileMetadataCache {
  private final class MetadataBox: NSObject {
    let metadata: VideoFileMetadata

    init(metadata: VideoFileMetadata) {
      self.metadata = metadata
    }
  }

  private static let metadataByFileID: NSCache<NSUUID, MetadataBox> = {
    let cache = NSCache<NSUUID, MetadataBox>()
    cache.countLimit = 512
    cache.totalCostLimit = 2 * 1024 * 1024
    return cache
  }()

  static func metadata(for file: FileRecord) -> VideoFileMetadata? {
    let cacheKey = file.id as NSUUID
    if let persistedMetadata = VideoFileMetadata(encoded: file.videoMetadata) {
      cache(persistedMetadata, forKey: cacheKey)
      return persistedMetadata
    }

    return metadataByFileID.object(forKey: cacheKey)?.metadata
  }

  static func storeEncodedMetadata(_ encodedMetadata: String?, for fileID: UUID) {
    let cacheKey = fileID as NSUUID
    guard let metadata = VideoFileMetadata(encoded: encodedMetadata) else {
      metadataByFileID.removeObject(forKey: cacheKey)
      return
    }
    cache(metadata, forKey: cacheKey)
  }

  private static func cache(_ metadata: VideoFileMetadata, forKey key: NSUUID) {
    metadataByFileID.setObject(
      MetadataBox(metadata: metadata),
      forKey: key,
      cost: max(metadata.encoded.utf8.count, 1)
    )
  }
}
