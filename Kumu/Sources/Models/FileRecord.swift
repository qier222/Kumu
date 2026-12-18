import Foundation
import SwiftData

@Model
final class FileRecord {
  @Attribute(.unique) var id: UUID
  var path: String
  var size: Int64
  var createdAt: Date
  var isDirectory: Bool
  @Attribute(.externalStorage) var videoThumbnail: Data?
  var videoMetadata: String?

  init(
    id: UUID = UUID(),
    path: String,
    size: Int64 = 0,
    createdAt: Date = .now,
    isDirectory: Bool = false,
    videoThumbnail: Data? = nil,
    videoMetadata: String? = nil
  ) {
    self.id = id
    self.path = path
    self.size = size
    self.createdAt = createdAt
    self.isDirectory = isDirectory
    self.videoThumbnail = videoThumbnail
    self.videoMetadata = videoMetadata
  }
}
