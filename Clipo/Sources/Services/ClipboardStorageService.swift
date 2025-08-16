import AppKit
import Logging
import SwiftData

final class ClipboardStorageService {
  let modelContext: ModelContext
  private let logger = Logger(label: "com.getclipo.clipboard-storage")

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func addText(source: ClipRecordSource, text: String, ) -> ClipRecord? {
    logger.info("💾 开始保存文本内容: \(text.prefix(100))...")

    let record = ClipRecord(
      id: UUID(),
      type: .text,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      textContent: text
    )

    do {
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 文本内容已保存")
      return record
    } catch {
      logger.error("❌ 保存文本内容失败: \(error)")
      return nil
    }
  }

  func addImage(source: ClipRecordSource, imageInput: ImageInput) {
    // 获取图片
    var image: NSImage
    switch imageInput {
    case .image(let imageInput):
      image = imageInput
    case .filePath(let imageFilePath):
      let imageFromFilePath = NSImage(contentsOfFile: imageFilePath)
      guard let imageFromFilePath = imageFromFilePath else {
        logger.error("❌ 无法从文件路径获取图片: \(imageFilePath)")
        return
      }
      image = imageFromFilePath
    }

    // 生成缩略图
    let thumbnailHeight: CGFloat = 200
    let imageThumbnail: NSImage
    if image.size.width > thumbnailHeight {
      imageThumbnail = ImageUtils.resized(image: image, target: .height(thumbnailHeight))
    } else {
      imageThumbnail = image
    }
    guard imageThumbnail.tiffRepresentation != nil else {
      logger.error("❌ 缩略图无法生成 tiff 数据")
      return
    }

    let id = UUID()

    // 将缩略图转换为 png 文件
    var thumbnailPngData: Data?
    if let thumbnailTiffData = imageThumbnail.tiffRepresentation,
      let thumbnailRep = NSBitmapImageRep(data: thumbnailTiffData),
      let pngData = thumbnailRep.representation(using: .png, properties: [:])
    {
      thumbnailPngData = pngData
    }
    guard let thumbnailPngData = thumbnailPngData else {
      logger.error("❌ 缩略图无法转换为 png 数据")
      return
    }

    // 如果 imageInput 是 .image 则保存图片至应用内部存储
    var imageFilePath: String?
    if case .image(let image) = imageInput {
      imageFilePath = ImageFileStorage.shared.saveImage(image, id: id)
    }
    logger.info("🖼️ 图片文件路径: \(imageFilePath ?? "nil")")

    let record = ClipRecord(
      id: id,
      type: .image,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      imageThumbnail: thumbnailPngData,
      imageHeight: Int(image.size.height),
      imageWidth: Int(image.size.width),
      imageFilePath: imageFilePath,
    )
    do {
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 图片内容已保存")
    } catch {
      logger.error("❌ 保存图片内容失败: \(error)")
    }

  }

  func addFiles(source: ClipRecordSource, files: [String], ) {
    // let item = ClipRecord(
    //   type: .files, filesPaths: files, sourceApp: source?.name, sourceAppBundleId: source?.bundleId,
    //   sourceAppIconData: source?.iconData)
    // context.insert(item)
    // do {
    //   try context.save()
    //   logger.info("文件剪贴板项目已保存")
    // } catch {
    //   logger.error("保存文件剪贴板项目失败: \(error)")
    // }
  }

  func deleteRecord(_ item: ClipRecord) {
    do {
      try modelContext.transaction {
        modelContext.delete(item)
      }
      logger.info("剪贴板项目已删除")
    } catch {
      logger.error("删除剪贴板项目失败: \(error)")
    }
  }

  func updateRecord(id: UUID, changes: (ClipRecord) -> Void) throws {
    let descriptor = FetchDescriptor<ClipRecord>(
      predicate: #Predicate { $0.id == id }
    )

    guard let record = try modelContext.fetch(descriptor).first else {
      throw NSError(
        domain: "UpdateError", code: 404, userInfo: [NSLocalizedDescriptionKey: "Record not found"])
    }

    try modelContext.transaction {
      changes(record)
    }
  }

  func clear() {
    do {
      try modelContext.transaction {
        let items = try modelContext.fetch(FetchDescriptor<ClipRecord>())
        for item in items {
          modelContext.delete(item)
        }
      }
    } catch {
      logger.error("清空剪贴板历史记录失败: \(error)")
    }
  }
}

struct ClipRecordSource {
  let name: String
  let bundleId: String
}

enum ImageInput {
  case image(NSImage)
  case filePath(String)
}
