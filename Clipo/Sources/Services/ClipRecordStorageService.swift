import AppKit
import Logging
import SwiftData

final class ClipRecordStorageService {
  let modelContext: ModelContext
  private let logger = Logger(label: "com.getclipo.clip-record-storage-service")

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func addText(source: ClipRecordSource, text: String, ) -> ClipRecord? {
    logger.info("💾 开始保存文本内容")

    let record = ClipRecord(
      id: UUID(),
      type: .text,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      text: text,
      textCount: text.count,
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

    let id = UUID()

    // 生成缩略图
    let imageThumbnail = generateThumbnailData(from: image)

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
      imageThumbnail: imageThumbnail,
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

  func addFiles(source: ClipRecordSource, files: [URL], ) {
    let fileRecords = files.map { file in
      let normalized = FileUtils.normalizedFileURL(fromPath: file.path()).path

      // 检测是否为文件夹
      let isDir: Bool
      do {
        let resourceValues = try URL(fileURLWithPath: normalized).resourceValues(forKeys: [
          .isDirectoryKey
        ])
        isDir = resourceValues.isDirectory ?? false
      } catch {
        isDir = false
      }

      return FileRecord(
        id: UUID(),
        path: normalized,
        size: 0,
        createdAt: .now,
        isDirectory: isDir
      )
    }

    let record = ClipRecord(
      id: UUID(),
      type: .files,
      sourceApp: source.name,
      sourceAppBundleId: source.bundleId,
      files: fileRecords
    )

    do {
      try modelContext.transaction {
        modelContext.insert(record)
      }
      logger.info("✅ 文件内容已保存")
    } catch {
      logger.error("❌ 保存文件内容失败: \(error)")
    }

    // 计算每个文件/目录的实际大小，并在全部计算完成后统一写入数据库
    let inputs = fileRecords.map { (id: $0.id, path: $0.path) }
    updateFileSize(recordId: record.id, files: inputs)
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

  func eraseHistory() {
    do {
      try modelContext.transaction {
        var descriptor = FetchDescriptor<ClipRecord>(
          predicate: #Predicate { $0.space == nil }
        )
        descriptor.propertiesToFetch = [\ClipRecord.id]
        let items = try modelContext.fetch(descriptor)
        for item in items {
          modelContext.delete(item)
        }
      }
      logger.info("✅ 剪贴板历史记录已清空")
    } catch {
      logger.error("清空剪贴板历史记录失败: \(error)")
    }
  }

  private func updateFileSize(recordId: UUID, files: [(id: UUID, path: String)]) {
    Task.detached { [weak self] in
      guard let self = self else { return }

      let results: [(UUID, Int64)] = await withTaskGroup(of: (UUID, Int64).self) { group in
        for file in files {
          group.addTask {
            let url = FileUtils.normalizedFileURL(fromPath: file.path)
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)

            let size: Int64
            if exists {
              if isDirectory.boolValue {
                size = (try? FileUtils.directorySize(at: url)) ?? 0
              } else {
                size = (try? FileUtils.fileSizeBytes(at: url)) ?? 0
              }
            } else {
              size = 0
            }
            return (file.id, size)
          }
        }

        var collected: [(UUID, Int64)] = []
        for await result in group {
          collected.append(result)
        }
        return collected
      }

      let sizesById = Dictionary(uniqueKeysWithValues: results)

      await MainActor.run {
        do {
          try self.updateRecord(id: recordId) { rec in
            guard let files = rec.files else { return }
            for file in files {
              if let newSize = sizesById[file.id] {
                file.size = newSize
              }
            }
          }
          self.logger.info("✅ 已更新文件大小（\(results.count) 个）")
        } catch {
          self.logger.error("❌ 更新文件大小失败: \(error)")
        }
      }
    }
  }

  private func generateThumbnailData(from: NSImage) -> Data? {
    let thumbnailHeight: CGFloat = 200
    let imageThumbnail: NSImage
    if from.size.width > thumbnailHeight {
      imageThumbnail = from.resized(.height(thumbnailHeight))
    } else {
      imageThumbnail = from
    }
    guard imageThumbnail.tiffRepresentation != nil else {
      logger.error("❌ 缩略图无法生成 tiff 数据")
      return nil
    }

    var thumbnailPngData: Data?
    if let thumbnailTiffData = imageThumbnail.tiffRepresentation,
      let thumbnailRep = NSBitmapImageRep(data: thumbnailTiffData),
      let pngData = thumbnailRep.representation(using: .png, properties: [:])
    {
      thumbnailPngData = pngData
    }
    guard let thumbnailPngData = thumbnailPngData else {
      logger.error("❌ 缩略图无法转换为 png 数据")
      return nil
    }
    return thumbnailPngData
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
