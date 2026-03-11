import Foundation
import Logging
import SwiftData

actor ClipSpaceStorageService {
  private let modelContainer: ModelContainer
  private let logger = Logger(label: "com.getclipo.clip-space-storage-service")

  init(modelContainer: ModelContainer) {
    self.modelContainer = modelContainer
  }

  func createSpace(name: String = "", icon: String = "", iconType: IconType = .emoji) async -> UUID? {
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
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        modelContext.insert(space)
      }
      logger.info("✅ 创建 Space 成功: \(internalName)")
      return space.id
    } catch {
      logger.error("❌ 创建 Space 失败: \(error)")
      return nil
    }
  }

  func moveRecordToSpace(recordID: UUID, spaceID: UUID) async {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: recordID, in: modelContext),
        let space = try fetchSpace(id: spaceID, in: modelContext)
      else {
        logger.error("❌ 移动剪贴板项目失败，找不到记录或 Space")
        return
      }
      try modelContext.transaction {
        record.space = space
      }
    } catch {
      logger.error("❌ 移动剪贴板项目失败: \(error)")
    }
  }

  func removeRecordFromSpace(recordID: UUID) async {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: recordID, in: modelContext) else {
        logger.error("❌ removeRecordFromSpace 失败，找不到记录: \(recordID.uuidString)")
        return
      }
      try modelContext.transaction {
        record.space = nil
      }
    } catch {
      logger.error("❌ removeRecordFromSpace 失败: \(error)")
    }
  }

  func updateSpace(id: UUID, name: String? = nil, icon: String? = nil, iconType: IconType? = nil) async {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let space = try fetchSpace(id: id, in: modelContext) else {
        logger.error("❌ updateSpace 失败，找不到 Space: \(id.uuidString)")
        return
      }
      try modelContext.transaction {
        if let name {
          space.name = name
        }
        if let icon {
          space.icon = icon
        }
        if let iconType {
          space.iconType = iconType
        }
      }
    } catch {
      logger.error("❌ updateSpace 失败: \(error)")
    }
  }

  func deleteSpace(id: UUID) async {
    do {
      let modelContext = ModelContext(modelContainer)
      guard let space = try fetchSpace(id: id, in: modelContext) else {
        logger.error("❌ deleteSpace 失败，找不到 Space: \(id.uuidString)")
        return
      }
      try modelContext.transaction {
        modelContext.delete(space)
      }
    } catch {
      logger.error("❌ deleteSpace 失败: \(error)")
    }
  }

  private func fetchSpace(id: UUID, in modelContext: ModelContext) throws -> ClipSpace? {
    let descriptor = FetchDescriptor<ClipSpace>(
      predicate: #Predicate { $0.id == id }
    )
    return try modelContext.fetch(descriptor).first
  }

  private func fetchRecord(id: UUID, in modelContext: ModelContext) throws -> ClipRecord? {
    let descriptor = FetchDescriptor<ClipRecord>(
      predicate: #Predicate { $0.id == id }
    )
    return try modelContext.fetch(descriptor).first
  }
}
