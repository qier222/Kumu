import Foundation
import ImageIO
import SwiftData
import UniformTypeIdentifiers

@Model
final class ClipRecord {
  #Index<ClipRecord>(
    [\.lastPasteAt],
    [\.hiddenInHistory, \.lastPasteAt],
    [\.spaceAddedAt, \.lastPasteAt, \.createdAt]
  )

  @Attribute(.unique) var id: UUID
  var type: ClipRecordType
  var createdAt: Date
  var lastPasteAt: Date
  var pasteCount: Int
  /// Monotonic revision for list-card presentation data.
  ///
  /// Keeping this optional preserves lightweight migration for existing stores;
  /// legacy records are treated as revision zero.
  var renderRevision: Int?
  @Relationship(deleteRule: .nullify) var space: ClipSpace?
  var spaceAddedAt: Date?
  var hiddenInHistory: Bool?

  // Source app
  var sourceApp: String?
  var sourceAppBundleId: String?

  // Text card
  var text: String?
  var textCount: Int?

  // Image card
  @Attribute(.externalStorage) var imageThumbnail: Data?
  var imageHeight: Int?
  var imageWidth: Int?
  var imageFilePath: String?
  var imageFormat: ImageFormat?

  // File card
  @Relationship(deleteRule: .cascade) var files: [FileRecord]?

  // Rich text card
  var richText: String?
  var richTextFormat: RichTextFormat?

  // Color card
  var color: String?
  var colorFormat: ColorFormat?

  // Link card
  var linkTitle: String?
  @Attribute(.externalStorage) var linkImage: Data?
  @Attribute(.externalStorage) var linkFavicon: Data?
  var linkFaviconFilePath: String?

  init(
    id: UUID = UUID(),
    type: ClipRecordType,
    createdAt: Date = .now,
    lastPasteAt: Date = .now,
    pasteCount: Int = 0,
    renderRevision: Int = 0,
    space: ClipSpace? = nil,
    spaceAddedAt: Date? = nil,
    sourceApp: String? = nil,
    sourceAppBundleId: String? = nil,
    text: String? = nil,
    textCount: Int? = nil,
    imageThumbnail: Data? = nil,
    imageHeight: Int? = nil,
    imageWidth: Int? = nil,
    imageFilePath: String? = nil,
    imageFormat: ImageFormat? = nil,
    files: [FileRecord]? = nil,
    richText: String? = nil,
    richTextFormat: RichTextFormat? = nil,
    color: String? = nil,
    colorFormat: ColorFormat? = nil,
    linkTitle: String? = nil,
    linkImage: Data? = nil,
    linkFavicon: Data? = nil,
    linkFaviconFilePath: String? = nil,
    hiddenInHistory: Bool = false,
  ) {
    self.id = id
    self.type = type
    self.text = text
    self.imageThumbnail = imageThumbnail
    self.imageHeight = imageHeight
    self.imageWidth = imageWidth
    self.imageFilePath = imageFilePath
    self.imageFormat = imageFormat
    self.files = files
    self.richText = richText
    self.richTextFormat = richTextFormat
    self.color = color
    self.colorFormat = colorFormat
    self.linkTitle = linkTitle
    self.linkImage = linkImage
    self.linkFavicon = linkFavicon
    self.linkFaviconFilePath = linkFaviconFilePath
    self.createdAt = createdAt
    self.sourceApp = sourceApp
    self.sourceAppBundleId = sourceAppBundleId
    self.lastPasteAt = lastPasteAt
    self.pasteCount = pasteCount
    self.renderRevision = renderRevision
    self.space = space
    self.spaceAddedAt = spaceAddedAt
    self.textCount = textCount
    self.hiddenInHistory = hiddenInHistory
  }

  func bumpRenderRevision() {
    renderRevision = (renderRevision ?? 0) + 1
  }
}

enum ClipRecordType: String, Codable, Hashable, Sendable {
  case text
  case image
  case files
  case video
  case richText
  case color
  case link
}

enum RichTextFormat: String, Codable, Sendable {
  case rtf
  case html
}

enum ColorFormat: String, Codable, Sendable, CaseIterable {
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

enum ImageFormat: String, Codable, Sendable {
  case png
  case jpg
  case jpeg
  case gif
  case webp
  case heic
  case heif
  case bmp
  case tiff
  case tif

  init?(fileExtension: String) {
    self.init(rawValue: fileExtension.lowercased())
  }

  init?(imageData: Data) {
    guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
      let type = CGImageSourceGetType(source),
      let uniformType = UTType(type as String),
      let fileExtension = uniformType.preferredFilenameExtension
    else {
      return nil
    }

    self.init(fileExtension: fileExtension)
  }
}
