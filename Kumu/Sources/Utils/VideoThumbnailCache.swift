import Foundation

enum VideoThumbnailCache {
  private static let lock = NSLock()
  private static var thumbnailsByFileID: [UUID: Data] = [:]

  static func thumbnail(for file: FileRecord) -> Data? {
    if let thumbnail = file.videoThumbnail {
      return thumbnail
    }

    return thumbnail(for: file.id)
  }

  static func storeThumbnail(_ thumbnail: Data, for fileID: UUID) {
    lock.lock()
    defer { lock.unlock() }

    thumbnailsByFileID[fileID] = thumbnail
  }

  private static func thumbnail(for fileID: UUID) -> Data? {
    lock.lock()
    defer { lock.unlock() }

    return thumbnailsByFileID[fileID]
  }
}
