//
//  ClipboardStorage.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import AppKit
import Logging
import SwiftData

struct ClipRecordSource {
  let name: String
  let bundleId: String
  let iconData: Data
}

struct ClipboardStorage {
  let context: ModelContext
  private let logger = Logger(label: "clipo.clipboard-storage")

  init(context: ModelContext) {
    self.context = context
  }

  func addText(_ text: String, source: ClipRecordSource?) {
    logger.info("💾 开始保存文本内容: \(text.prefix(100))...")

    do {
      try context.transaction {
        let item = ClipRecord(
          type: .text,
          sourceApp: source?.name,
          sourceAppBundleId: source?.bundleId,
          sourceAppIconData: source?.iconData,
          textContent: text
        )
        context.insert(item)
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
      try context.transaction {
        context.delete(item)
      }
      logger.info("剪贴板项目已删除")
    } catch {
      logger.error("删除剪贴板项目失败: \(error)")
    }
  }

  func truncate() {
    do {
      try context.transaction {
        let items = try context.fetch(FetchDescriptor<ClipRecord>())
        for item in items {
          context.delete(item)
        }
      }
    } catch {
      logger.error("Truncate 失败: \(error)")
    }
  }
}
