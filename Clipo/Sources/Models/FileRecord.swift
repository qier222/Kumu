import Foundation
import SwiftData

@Model
final class FileRecord {
  @Attribute(.unique) var id: UUID
  var path: String
  var size: Int
  var createdAt: Date

  init(id: UUID = UUID(), path: String, size: Int, createdAt: Date = .now) {
    self.id = id
    self.path = path
    self.size = size
    self.createdAt = createdAt
  }
}
