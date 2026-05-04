import Foundation
import SwiftData

@Model
final class FileRecord {
  @Attribute(.unique) var id: UUID
  var path: String
  var size: Int64
  var createdAt: Date
  var isDirectory: Bool
  @Attribute(.externalStorage) var securityScopedBookmarkData: Data?
  @Attribute(.externalStorage) var videoThumbnail: Data?
  var videoDuration: TimeInterval?

  init(
    id: UUID = UUID(),
    path: String,
    size: Int64 = 0,
    createdAt: Date = .now,
    isDirectory: Bool = false,
    securityScopedBookmarkData: Data? = nil,
    videoThumbnail: Data? = nil,
    videoDuration: TimeInterval? = nil
  ) {
    self.id = id
    self.path = path
    self.size = size
    self.createdAt = createdAt
    self.isDirectory = isDirectory
    self.securityScopedBookmarkData = securityScopedBookmarkData
    self.videoThumbnail = videoThumbnail
    self.videoDuration = videoDuration
  }
}
