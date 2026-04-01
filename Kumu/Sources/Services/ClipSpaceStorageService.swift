import Foundation
import Logging
import SwiftData

actor ClipSpaceStorageService {
  private let modelContainer: ModelContainer
  private let logger = Logger(label: Constants.loggerLabel("clip-space-storage-service"))
  private let sortSpacing: Double = 1_000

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

    do {
      let modelContext = ModelContext(modelContainer)
      let spaces = try fetchSpaces(in: modelContext)
      let nextSortOrder = (spaces.map(\.sortOrder).max() ?? 0) + sortSpacing
      let space = ClipSpace(
        name: internalName,
        icon: internalIcon,
        iconType: iconType,
        sortOrder: nextSortOrder
      )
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
      logger.info(
        "🚚 开始移动卡片到 Space: recordID=\(recordID.uuidString), spaceID=\(spaceID.uuidString)"
      )
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: recordID, in: modelContext),
        let space = try fetchSpace(id: spaceID, in: modelContext)
      else {
        logger.error("❌ 移动剪贴板项目失败，找不到记录或 Space")
        return
      }
      try modelContext.transaction {
        record.space = space
        record.spaceAddedAt = .now
      }
      logger.info(
        "✅ 卡片已移动到 Space: recordID=\(recordID.uuidString), targetSpace=\(space.name)"
      )
    } catch {
      logger.error("❌ 移动剪贴板项目失败: \(error)")
    }
  }

  func removeRecordFromSpace(recordID: UUID) async {
    do {
      logger.info("🚚 开始将卡片移出 Space: recordID=\(recordID.uuidString)")
      let modelContext = ModelContext(modelContainer)
      guard let record = try fetchRecord(id: recordID, in: modelContext) else {
        logger.error("❌ removeRecordFromSpace 失败，找不到记录: \(recordID.uuidString)")
        return
      }
      try modelContext.transaction {
        record.space = nil
        record.spaceAddedAt = nil
      }
      logger.info("✅ 卡片已移出 Space: recordID=\(recordID.uuidString)")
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

  func normalizeSpaceSortOrders() async {
    do {
      let modelContext = ModelContext(modelContainer)
      let spaces = try fetchSpaces(in: modelContext)
      let sortedSpaces = spaces.sorted {
        let lhsSortOrder = $0.sortOrder == 0
          ? $0.createdAt.timeIntervalSinceReferenceDate
          : $0.sortOrder
        let rhsSortOrder = $1.sortOrder == 0
          ? $1.createdAt.timeIntervalSinceReferenceDate
          : $1.sortOrder
        if lhsSortOrder == rhsSortOrder {
          return $0.createdAt < $1.createdAt
        }
        return lhsSortOrder < rhsSortOrder
      }
      var requiresUpdate = false

      for (index, space) in sortedSpaces.enumerated() {
        let expectedSortOrder = Double(index + 1) * sortSpacing
        if space.sortOrder != expectedSortOrder {
          requiresUpdate = true
          break
        }
      }

      guard requiresUpdate else { return }

      try modelContext.transaction {
        for (index, space) in sortedSpaces.enumerated() {
          space.sortOrder = Double(index + 1) * sortSpacing
        }
      }
    } catch {
      logger.error("❌ normalizeSpaceSortOrders 失败: \(error)")
    }
  }

  func reorderSpaces(idsInOrder: [UUID]) async {
    guard !idsInOrder.isEmpty else { return }

    do {
      let modelContext = ModelContext(modelContainer)
      let spaces = try fetchSpaces(in: modelContext)
      let spaceMap = Dictionary(uniqueKeysWithValues: spaces.map { ($0.id, $0) })

      try modelContext.transaction {
        for (index, id) in idsInOrder.enumerated() {
          guard let space = spaceMap[id] else { continue }
          space.sortOrder = Double(index + 1) * sortSpacing
        }
      }
    } catch {
      logger.error("❌ reorderSpaces 失败: \(error)")
    }
  }

  private func fetchSpace(id: UUID, in modelContext: ModelContext) throws -> ClipSpace? {
    let descriptor = FetchDescriptor<ClipSpace>(
      predicate: #Predicate { $0.id == id }
    )
    return try modelContext.fetch(descriptor).first
  }

  private func fetchSpaces(in modelContext: ModelContext) throws -> [ClipSpace] {
    let descriptor = FetchDescriptor<ClipSpace>(
      sortBy: [
        SortDescriptor(\.sortOrder, order: .forward),
        SortDescriptor(\.createdAt, order: .forward),
      ]
    )
    return try modelContext.fetch(descriptor)
  }

  private func fetchRecord(id: UUID, in modelContext: ModelContext) throws -> ClipRecord? {
    let descriptor = FetchDescriptor<ClipRecord>(
      predicate: #Predicate { $0.id == id }
    )
    return try modelContext.fetch(descriptor).first
  }
}
