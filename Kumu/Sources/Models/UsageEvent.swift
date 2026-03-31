import Foundation
import SwiftData

@Model
final class UsageEvent {
  @Attribute(.unique) var id: UUID
  var timestamp: Date
  var year: Int
  var month: Int
  var day: Int
  var hour: Int
  var dayKey: String
  var type: UsageEventType
  var recordID: UUID?
  var contentType: ClipRecordType?
  var sourceApp: String?
  var sourceAppBundleId: String?
  var targetApp: String?
  var targetAppBundleId: String?

  init(
    id: UUID = UUID(),
    timestamp: Date = .now,
    type: UsageEventType,
    recordID: UUID? = nil,
    contentType: ClipRecordType? = nil,
    sourceApp: String? = nil,
    sourceAppBundleId: String? = nil,
    targetApp: String? = nil,
    targetAppBundleId: String? = nil
  ) {
    let calendar = Calendar.autoupdatingCurrent
    let components = calendar.dateComponents([.year, .month, .day, .hour], from: timestamp)
    let year = components.year ?? 0
    let month = components.month ?? 0
    let day = components.day ?? 0
    let hour = components.hour ?? 0

    self.id = id
    self.timestamp = timestamp
    self.year = year
    self.month = month
    self.day = day
    self.hour = hour
    self.dayKey = String(format: "%04d-%02d-%02d", year, month, day)
    self.type = type
    self.recordID = recordID
    self.contentType = contentType
    self.sourceApp = sourceApp
    self.sourceAppBundleId = sourceAppBundleId
    self.targetApp = targetApp
    self.targetAppBundleId = targetAppBundleId
  }
}

enum UsageEventType: String, Codable, Hashable, Sendable {
  case copy
  case paste
  case windowOpen
  case search
}
