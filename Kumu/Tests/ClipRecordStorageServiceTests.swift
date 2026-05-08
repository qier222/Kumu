import SwiftData
import XCTest

@testable import Kumu

final class ClipRecordStorageServiceTests: XCTestCase {

  func testHistoryDeleteHidesRecordWhenItBelongsToSpace() async throws {
    let modelContainer = try makeModelContainer()
    let space = ClipSpace(name: "Work", icon: "W")
    let record = ClipRecord(type: .text, space: space, text: "Pinned text")
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(space)
      modelContext.insert(record)
    }

    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    await sut.deleteRecord(id: record.id, mode: .history)

    let fetchedRecord = try fetchRecord(id: record.id, from: modelContainer)
    XCTAssertNotNil(fetchedRecord)
    XCTAssertEqual(fetchedRecord?.space?.id, space.id)
    XCTAssertEqual(fetchedRecord?.hiddenInHistory, true)
  }

  func testHistoryDeletePermanentlyDeletesRecordWithoutSpace() async throws {
    let modelContainer = try makeModelContainer()
    let record = ClipRecord(type: .text, text: "History text")
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(record)
    }

    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    await sut.deleteRecord(id: record.id, mode: .history)

    XCTAssertNil(try fetchRecord(id: record.id, from: modelContainer))
  }

  func testPermanentDeleteRemovesRecordEvenWhenItBelongsToSpace() async throws {
    let modelContainer = try makeModelContainer()
    let space = ClipSpace(name: "Work", icon: "W")
    let record = ClipRecord(type: .text, space: space, text: "Pinned text")
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(space)
      modelContext.insert(record)
    }

    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    await sut.deleteRecord(id: record.id, mode: .permanent)

    XCTAssertNil(try fetchRecord(id: record.id, from: modelContainer))
  }

  func testEraseHistoryDeletesHistoryRecordsAndHidesSpaceRecords() async throws {
    let modelContainer = try makeModelContainer()
    let space = ClipSpace(name: "Work", icon: "W")
    let historyRecord = ClipRecord(type: .text, text: "History text")
    let spaceRecord = ClipRecord(type: .text, space: space, text: "Pinned text")
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(space)
      modelContext.insert(historyRecord)
      modelContext.insert(spaceRecord)
    }

    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    await sut.eraseHistory()

    XCTAssertNil(try fetchRecord(id: historyRecord.id, from: modelContainer))
    let fetchedSpaceRecord = try fetchRecord(id: spaceRecord.id, from: modelContainer)
    XCTAssertNotNil(fetchedSpaceRecord)
    XCTAssertEqual(fetchedSpaceRecord?.space?.id, space.id)
    XCTAssertEqual(fetchedSpaceRecord?.hiddenInHistory, true)
  }

  func testEraseHistoryBeforeCutoffOnlyClearsExpiredHistory() async throws {
    let modelContainer = try makeModelContainer()
    let cutoffDate = Date(timeIntervalSince1970: 1_000)
    let oldDate = Date(timeInterval: -100, since: cutoffDate)
    let recentDate = Date(timeInterval: 100, since: cutoffDate)
    let space = ClipSpace(name: "Work", icon: "W")
    let oldHistoryRecord = ClipRecord(type: .text, createdAt: oldDate, text: "Old history")
    let recentHistoryRecord = ClipRecord(type: .text, createdAt: recentDate, text: "Recent history")
    let oldSpaceRecord = ClipRecord(
      type: .text,
      createdAt: oldDate,
      space: space,
      text: "Old pinned"
    )
    let recentSpaceRecord = ClipRecord(
      type: .text,
      createdAt: recentDate,
      space: space,
      text: "Recent pinned"
    )
    let oldHistoryRecordID = oldHistoryRecord.id
    let recentHistoryRecordID = recentHistoryRecord.id
    let oldSpaceRecordID = oldSpaceRecord.id
    let recentSpaceRecordID = recentSpaceRecord.id

    try insert(into: modelContainer) { modelContext in
      modelContext.insert(space)
      modelContext.insert(oldHistoryRecord)
      modelContext.insert(recentHistoryRecord)
      modelContext.insert(oldSpaceRecord)
      modelContext.insert(recentSpaceRecord)
    }

    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    await sut.eraseHistory(before: cutoffDate)

    XCTAssertNil(try fetchRecord(id: oldHistoryRecordID, from: modelContainer))
    XCTAssertNotNil(try fetchRecord(id: recentHistoryRecordID, from: modelContainer))

    let fetchedOldSpaceRecord = try fetchRecord(id: oldSpaceRecordID, from: modelContainer)
    XCTAssertNotNil(fetchedOldSpaceRecord)
    XCTAssertEqual(fetchedOldSpaceRecord?.space?.id, space.id)
    XCTAssertEqual(fetchedOldSpaceRecord?.hiddenInHistory, true)

    let fetchedRecentSpaceRecord = try fetchRecord(id: recentSpaceRecordID, from: modelContainer)
    XCTAssertNotNil(fetchedRecentSpaceRecord)
    XCTAssertEqual(fetchedRecentSpaceRecord?.space?.id, space.id)
    XCTAssertEqual(fetchedRecentSpaceRecord?.hiddenInHistory, false)
  }

  private func makeModelContainer() throws -> ModelContainer {
    let schema = Schema([ClipRecord.self, ClipSpace.self, FileRecord.self, UsageEvent.self])
    let configuration = ModelConfiguration(
      "ClipRecordStorageServiceTests-\(UUID().uuidString)",
      schema: schema,
      isStoredInMemoryOnly: true
    )
    return try ModelContainer(for: schema, configurations: configuration)
  }

  private func insert(
    into modelContainer: ModelContainer,
    _ updates: (ModelContext) throws -> Void
  ) throws {
    let modelContext = ModelContext(modelContainer)
    try modelContext.transaction {
      try updates(modelContext)
    }
  }

  private func fetchRecord(id: UUID, from modelContainer: ModelContainer) throws -> ClipRecord? {
    let modelContext = ModelContext(modelContainer)
    let descriptor = FetchDescriptor<ClipRecord>(
      predicate: #Predicate { $0.id == id }
    )
    return try modelContext.fetch(descriptor).first
  }
}
