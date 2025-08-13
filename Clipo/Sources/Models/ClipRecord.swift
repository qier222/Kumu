import Foundation
import SwiftData

enum ClipboardType: String, Codable {
  case text
  case image
  case files
  case richText
  case color
}

@Model
final class ClipRecord {
  @Attribute(.unique) var id: UUID
  var type: ClipboardType
  var createdAt: Date
  var lastPasteAt: Date
  var pasteCount: Int
  var folder: ClipFolder?

  // Source app
  var sourceApp: String?
  var sourceAppBundleId: String?
  var sourceAppIconData: Data?

  // Text card
  var textContent: String?

  // Image card
  var imageThumbnail: Data?
  var imageHeight: Int?
  var imageWidth: Int?
  var imageFilePath: String?

  // File card
  var filesPaths: [String]?
  var filesSize: Int?

  // Rich text card
  var richTextContent: Data?

  init(
    id: UUID = UUID(),
    type: ClipboardType,
    createdAt: Date = .now,
    lastPasteAt: Date = .now,
    pasteCount: Int = 0,
    folder: ClipFolder? = nil,
    sourceApp: String? = nil,
    sourceAppBundleId: String? = nil,
    sourceAppIconData: Data? = nil,
    textContent: String? = nil,
    imageThumbnail: Data? = nil,
    imageHeight: Int? = nil,
    imageWidth: Int? = nil,
  ) {
    self.id = id
    self.type = type
    self.textContent = textContent
    self.imageThumbnail = imageThumbnail
    self.imageHeight = imageHeight
    self.imageWidth = imageWidth
    self.createdAt = createdAt
    self.sourceApp = sourceApp
    self.sourceAppBundleId = sourceAppBundleId
    self.sourceAppIconData = sourceAppIconData
    self.lastPasteAt = lastPasteAt
    self.pasteCount = pasteCount
    self.folder = folder
  }
}
