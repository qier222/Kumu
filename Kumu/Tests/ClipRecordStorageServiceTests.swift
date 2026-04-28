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
