import Foundation
import SwiftData

@Model
final class FileRecord {
  @Attribute(.unique) var id: UUID
  var path: String
  var size: Int64
  var createdAt: Date
  var isDirectory: Bool

  init(
    id: UUID = UUID(), path: String, size: Int64, createdAt: Date = .now, isDirectory: Bool = false
  ) {
    self.id = id
    self.path = path
    self.size = size
    self.createdAt = createdAt
    self.isDirectory = isDirectory
  }
}
