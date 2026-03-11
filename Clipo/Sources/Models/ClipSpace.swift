import Foundation
import SwiftData

@Model
final class ClipSpace {
  @Attribute(.unique) var id: UUID
  var name: String
  var icon: String
  var iconType: IconType
  var sortOrder: Double
  var createdAt: Date

  init(
    id: UUID = UUID(), name: String, icon: String = "", iconType: IconType = .emoji,
    sortOrder: Double? = nil,
    createdAt: Date = .now
  ) {
    self.id = id
    self.name = name
    self.icon = icon
    self.iconType = iconType
    self.sortOrder = sortOrder ?? createdAt.timeIntervalSinceReferenceDate
    self.createdAt = createdAt
  }
}

enum IconType: String, Codable, Sendable {
  case symbol
  case emoji
}

let historyClipSpace = ClipSpace(
  id: UUID(uuidString: "0faeb5fb-7c0f-41f3-977b-f53c08972099")!,
  name: String(localized: "general.history_space_name"),
  icon: "clock.arrow.trianglehead.counterclockwise.rotate.90", iconType: .symbol,
  createdAt: .distantPast
)
