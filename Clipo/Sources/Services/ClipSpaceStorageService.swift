import Logging
import SwiftData

struct ClipSpaceStorageService {
  let modelContext: ModelContext
  private let logger = Logger(label: "com.getclipo.clip-space-storage-service")

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func createSpace(name: String = "", icon: String = "", iconType: IconType = .emoji) -> ClipSpace {
    logger.info("💾 开始创建 Space: \(name)")
    var internalIcon = icon
    let randomEmoji = ["🔴", "🟠", "🟡", "🟢", "🔵", "🟣", "🟥", "🟧", "🟨", "🟩", "🟦", "🟪"]
    if icon.isEmpty {
      internalIcon = randomEmoji.randomElement()!
    }

    var internalName = name
    if name.isEmpty {
      internalName = String(localized: "general.untitled")
    }

    let space = ClipSpace(name: internalName, icon: internalIcon, iconType: iconType)
    do {
      try modelContext.transaction {
        modelContext.insert(space)
      }
    } catch {
      logger.error("❌ 创建 Space 失败: \(error)")
    }
    return space
  }

  func moveRecordToSpace(record: ClipRecord, space: ClipSpace) {
    do {
      try modelContext.transaction {
        record.space = space
      }
    } catch {
      logger.error("❌ 移动剪贴板项目失败: \(error)")
    }
  }

  func removeRecordFromSpace(record: ClipRecord) {
    do {
      try modelContext.transaction {
        record.space = nil
      }
    } catch {
      logger.error("❌ removeRecordFromSpace 失败: \(error)")
    }
  }

  func updateSpace(space: ClipSpace) {
    do {
      try modelContext.transaction {
        modelContext.insert(space)
      }
    } catch {
      logger.error("❌ updateSpace 失败: \(error)")
    }
  }

  func deleteSpace(space: ClipSpace) {
    do {
      try modelContext.transaction {
        modelContext.delete(space)
      }
    } catch {
      logger.error("❌ deleteSpace 失败: \(error)")
    }
  }
}
