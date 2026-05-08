import Foundation

enum VideoFileMetadataCache {
  private static let lock = NSLock()
  private static var encodedMetadataByFileID: [UUID: String] = [:]

  static func metadata(for file: FileRecord) -> VideoFileMetadata? {
    if let metadata = VideoFileMetadata(encoded: file.videoMetadata) {
      return metadata
    }

    return VideoFileMetadata(encoded: encodedMetadata(for: file.id))
  }

  static func storeEncodedMetadata(_ encodedMetadata: String?, for fileID: UUID) {
    lock.lock()
    defer { lock.unlock() }

    encodedMetadataByFileID[fileID] = encodedMetadata
  }

  private static func encodedMetadata(for fileID: UUID) -> String? {
    lock.lock()
    defer { lock.unlock() }

    return encodedMetadataByFileID[fileID]
  }
}
