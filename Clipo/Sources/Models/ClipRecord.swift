//
//  ClipRecord.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import Foundation
import SwiftData

@Model
final class ClipRecord {
  @Attribute(.unique) var id: UUID
  var type: ClipboardType
  var createdAt: Date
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

  // File card
  var filesPaths: [String]?
  var filesSize: Int?

  // Rich text card
  var richTextContent: Data?

  init(
    id: UUID = UUID(),
    type: ClipboardType,
    createdAt: Date = .now,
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
  }
}

enum ClipboardType: String, Codable {
  case text
  case image
  case files
  case richText
}

// MARK: - ClipRecord 粘贴功能扩展
extension ClipRecord {

  // 粘贴当前记录到活跃应用
  func paste(using pasteService: PasteService) -> Bool {
    switch self.type {
    case .text:
      if let textContent = self.textContent {
        return pasteService.pasteText(textContent)
      }

    case .image:
      if let imageThumbnail = self.imageThumbnail {
        return pasteService.pasteImage(imageThumbnail)
      }

    case .richText:
      if let richTextContent = self.richTextContent {
        return pasteService.pasteRichText(richTextContent)
      }

    case .files:
      if let filesPaths = self.filesPaths {
        return pasteService.pasteFiles(filesPaths)
      }
    }

    return false
  }

  // 使用高级文本插入方法粘贴文本
  func pasteTextDirect(using pasteService: PasteService) -> Bool {
    guard self.type == .text, let textContent = self.textContent else {
      return false
    }

    return pasteService.insertTextToFocusedElement(textContent)
  }
}
