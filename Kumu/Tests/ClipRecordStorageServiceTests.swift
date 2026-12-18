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

  func testRenderRevisionIncrementsWhenCardPresentationChanges() async throws {
    let modelContainer = try makeModelContainer()
    let record = ClipRecord(type: .text, text: "#336699")
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(record)
    }
    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    let didUpdate = await sut.updateRecordToColor(id: record.id, color: "51,102,153,1")
    XCTAssertTrue(didUpdate)

    let fetchedRecord = try fetchRecord(id: record.id, from: modelContainer)
    XCTAssertEqual(fetchedRecord?.type, .color)
    XCTAssertEqual(fetchedRecord?.renderRevision, 1)
  }

  func testAddCapturedTextStoresRichTextInFinalTypeImmediately() async throws {
    let modelContainer = try makeModelContainer()
    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    let result = await sut.addCapturedText(
      source: .kumu,
      text: "Formatted text",
      richText: "{\\rtf1 Formatted text}",
      richTextFormat: .rtf
    )

    XCTAssertEqual(result?.contentType, .richText)
    let recordID = try XCTUnwrap(result?.recordID)
    let fetchedRecord = try fetchRecord(id: recordID, from: modelContainer)
    XCTAssertEqual(fetchedRecord?.type, .richText)
    XCTAssertEqual(fetchedRecord?.text, "Formatted text")
    XCTAssertEqual(fetchedRecord?.richTextFormat, .rtf)
    XCTAssertEqual(fetchedRecord?.renderRevision, 0)
  }

  func testAddCapturedTextStoresColorWithoutIntermediateTextMutation() async throws {
    let modelContainer = try makeModelContainer()
    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    let result = await sut.addCapturedText(
      source: .kumu,
      text: "#336699",
      richText: nil,
      richTextFormat: nil
    )

    XCTAssertEqual(result?.contentType, .color)
    let recordID = try XCTUnwrap(result?.recordID)
    let fetchedRecord = try fetchRecord(id: recordID, from: modelContainer)
    XCTAssertEqual(fetchedRecord?.type, .color)
    XCTAssertEqual(fetchedRecord?.text, "#336699")
    XCTAssertEqual(fetchedRecord?.renderRevision, 0)
  }

  func testAddCapturedTextPreservesOriginalColorFormat() async throws {
    let modelContainer = try makeModelContainer()
    let sut = ClipRecordStorageService(modelContainer: modelContainer)
    let samples: [(text: String, format: ColorFormat)] = [
      ("rgb(255, 0, 0)", .rgb),
      ("hsl(0, 100%, 50%)", .hsl),
      ("oklab(100% 0 0)", .oklab),
    ]

    for sample in samples {
      let result = await sut.addCapturedText(
        source: .kumu,
        text: sample.text,
        richText: nil,
        richTextFormat: nil
      )

      XCTAssertEqual(result?.contentType, .color)
      let recordID = try XCTUnwrap(result?.recordID)
      let fetchedRecord = try fetchRecord(id: recordID, from: modelContainer)
      XCTAssertEqual(fetchedRecord?.colorFormat, sample.format)
    }
  }

  func testAddImageRejectsInvalidImageData() async throws {
    let modelContainer = try makeModelContainer()
    let sut = ClipRecordStorageService(modelContainer: modelContainer)

    let recordID = await sut.addImage(
      source: .kumu,
      imageInput: .imageData(Data("not an image".utf8))
    )

    XCTAssertNil(recordID)
  }

  func testPermanentDeleteRemovesManagedImageFileAndPreservesExternalFile() async throws {
    let modelContainer = try makeModelContainer()
    let tempRoot = FileManager.default.temporaryDirectory
      .appendingPathComponent("kumu-image-cleanup-\(UUID().uuidString)", isDirectory: true)
    let managedDir = tempRoot.appendingPathComponent("Managed", isDirectory: true)
    let externalDir = tempRoot.appendingPathComponent("External", isDirectory: true)
    try FileManager.default.createDirectory(at: managedDir, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: externalDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempRoot) }

    let managedFile = managedDir.appendingPathComponent("\(UUID().uuidString).png")
    let externalFile = externalDir.appendingPathComponent("user-photo.png")
    try Data([0x89, 0x50, 0x4E, 0x47]).write(to: managedFile)
    try Data([0x89, 0x50, 0x4E, 0x47]).write(to: externalFile)

    let managedRecord = ClipRecord(type: .image, imageFilePath: managedFile.path)
    let externalRecord = ClipRecord(type: .image, imageFilePath: externalFile.path)
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(managedRecord)
      modelContext.insert(externalRecord)
    }

    let sut = ClipRecordStorageService(
      modelContainer: modelContainer,
      imageFileStorage: ImageFileStorage(storageDir: managedDir)
    )

    await sut.deleteRecord(id: managedRecord.id, mode: .permanent)
    await sut.deleteRecord(id: externalRecord.id, mode: .permanent)

    XCTAssertFalse(FileManager.default.fileExists(atPath: managedFile.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: externalFile.path))
  }

  func testEraseHistoryDeletesManagedImagesForDeletedRecordsOnly() async throws {
    let modelContainer = try makeModelContainer()
    let managedDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("kumu-erase-history-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: managedDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: managedDir) }

    let historyImage = managedDir.appendingPathComponent("\(UUID().uuidString).png")
    let spaceImage = managedDir.appendingPathComponent("\(UUID().uuidString).png")
    try Data([0x01, 0x02]).write(to: historyImage)
    try Data([0x03, 0x04]).write(to: spaceImage)

    let space = ClipSpace(name: "Pinned", icon: "P")
    let historyRecord = ClipRecord(type: .image, imageFilePath: historyImage.path)
    let spaceRecord = ClipRecord(type: .image, space: space, imageFilePath: spaceImage.path)
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(space)
      modelContext.insert(historyRecord)
      modelContext.insert(spaceRecord)
    }

    let sut = ClipRecordStorageService(
      modelContainer: modelContainer,
      imageFileStorage: ImageFileStorage(storageDir: managedDir)
    )

    await sut.eraseHistory()

    XCTAssertFalse(FileManager.default.fileExists(atPath: historyImage.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: spaceImage.path))
  }

  func testClearDeletesAllManagedImageFiles() async throws {
    let modelContainer = try makeModelContainer()
    let managedDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("kumu-clear-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: managedDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: managedDir) }

    let imageFile = managedDir.appendingPathComponent("\(UUID().uuidString).png")
    try Data([0x01, 0x02]).write(to: imageFile)

    let record = ClipRecord(type: .image, imageFilePath: imageFile.path)
    try insert(into: modelContainer) { modelContext in
      modelContext.insert(record)
    }

    let sut = ClipRecordStorageService(
      modelContainer: modelContainer,
      imageFileStorage: ImageFileStorage(storageDir: managedDir)
    )

    await sut.clear()

    XCTAssertFalse(FileManager.default.fileExists(atPath: imageFile.path))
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
