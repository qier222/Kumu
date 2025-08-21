import Foundation
import SwiftData

@Model
final class ClipRecord {
  @Attribute(.unique) var id: UUID
  var type: ClipRecordType
  var createdAt: Date
  var lastPasteAt: Date
  var pasteCount: Int
  @Relationship(deleteRule: .cascade) var folder: ClipFolderRecord?

  // Source app
  var sourceApp: String?
  var sourceAppBundleId: String?

  // Text card
  var textContent: String?
  var textContentLength: Int?

  // Image card
  @Attribute(.externalStorage) var imageThumbnail: Data?
  var imageHeight: Int?
  var imageWidth: Int?
  var imageFilePath: String?

  // File card
  @Relationship(deleteRule: .cascade) var files: [FileRecord]?

  // Rich text card
  var richTextContent: String?
  var richTextFormat: RichTextFormat?

  // Color card
  var color: String?
  var colorFormat: ColorFormat?

  // Link card
  var linkTitle: String?
  @Attribute(.externalStorage) var linkImage: Data?

  init(
    id: UUID = UUID(),
    type: ClipRecordType,
    createdAt: Date = .now,
    lastPasteAt: Date = .now,
    pasteCount: Int = 0,
    folder: ClipFolderRecord? = nil,
    sourceApp: String? = nil,
    sourceAppBundleId: String? = nil,
    textContent: String? = nil,
    imageThumbnail: Data? = nil,
    imageHeight: Int? = nil,
    imageWidth: Int? = nil,
    imageFilePath: String? = nil,
    files: [FileRecord]? = nil,
    richTextContent: String? = nil,
    richTextFormat: RichTextFormat? = nil,
    color: String? = nil,
    colorFormat: ColorFormat? = nil,
    linkTitle: String? = nil,
    linkImage: Data? = nil,
  ) {
    self.id = id
    self.type = type
    self.textContent = textContent
    self.imageThumbnail = imageThumbnail
    self.imageHeight = imageHeight
    self.imageWidth = imageWidth
    self.imageFilePath = imageFilePath
    self.files = files
    self.richTextContent = richTextContent
    self.richTextFormat = richTextFormat
    self.color = color
    self.colorFormat = colorFormat
    self.linkTitle = linkTitle
    self.linkImage = linkImage
    self.createdAt = createdAt
    self.sourceApp = sourceApp
    self.sourceAppBundleId = sourceAppBundleId
    self.lastPasteAt = lastPasteAt
    self.pasteCount = pasteCount
    self.folder = folder
  }
}

enum ClipRecordType: String, Codable {
  case text
  case image
  case files
  case richText
  case color
  case link
}

enum RichTextFormat: String, Codable {
  case rtf
  case html
}

enum ColorFormat: String, Codable {
  case hex
  case rgb
  case hsl
  case hwb
  case cmyk
  case lab
  case lch
  case oklab
  case oklch
}
