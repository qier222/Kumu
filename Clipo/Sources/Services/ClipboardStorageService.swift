import AppKit
import Logging
import SwiftData

struct ClipRecordSource {
  let name: String
  let bundleId: String
  let iconData: Data
}

final class ClipboardStorageService {
  let modelContext: ModelContext
  private let logger = Logger(label: "com.getclipo.clipboard-storage")

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func addText(_ text: String, source: ClipRecordSource?) {
    logger.info("💾 开始保存文本内容: \(text.prefix(100))...")

    do {
      try modelContext.transaction {
        let item = ClipRecord(
          type: .text,
          sourceApp: source?.name,
          sourceAppBundleId: source?.bundleId,
          sourceAppIconData: source?.iconData,
          textContent: text
        )
        modelContext.insert(item)
      }
      logger.info("✅ 文本内容已保存")
    } catch {
      logger.error("❌ 保存文本内容失败: \(error)")
    }
  }

  func addImage(_ image: NSImage, source: ClipRecordSource?) {
    // let id = UUID()
    // guard let imageData = image.tiffRepresentation else { return }

    // let item = ClipRecord(id: id, type: .image)
    // context.insert(item)

    // do {
    //   try context.save()
    //   logger.info("图片剪贴板项目已保存")
    // } catch {
    //   logger.error("保存图片剪贴板项目失败: \(error)")
    // }
  }

  func addFiles(_ files: [String], source: ClipRecordSource?) {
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

  func deleteItem(_ item: ClipRecord) {
    do {
      try modelContext.transaction {
        modelContext.delete(item)
      }
      logger.info("剪贴板项目已删除")
    } catch {
      logger.error("删除剪贴板项目失败: \(error)")
    }
  }

  func truncate() {
    do {
      try modelContext.transaction {
        let items = try modelContext.fetch(FetchDescriptor<ClipRecord>())
        for item in items {
          modelContext.delete(item)
        }
      }
    } catch {
      logger.error("Truncate 失败: \(error)")
    }
  }
}
