import Defaults
import SwiftData
import XCTest

@testable import Kumu

final class SeedDataServiceTests: XCTestCase {

  func testSeedKeepsHistorySeedDataAndHidesExampleRecordsFromHistory() async throws {
    let previousHasSeededSampleData = Defaults[.hasSeededSampleData]
    defer {
      Defaults[.hasSeededSampleData] = previousHasSeededSampleData
    }

    let modelContainer = try makeModelContainer()
    let sut = SeedDataService(modelContainer: modelContainer, finalizeExampleRecords: false)

    let didSeed = await sut.seed(force: true)

    XCTAssertTrue(didSeed)

    let modelContext = ModelContext(modelContainer)
    let records = try modelContext.fetch(FetchDescriptor<ClipRecord>())
    XCTAssertFalse(records.isEmpty)

    let exampleRecords = records.filter { $0.space?.name == "Examples" }
    XCTAssertFalse(exampleRecords.isEmpty)
    XCTAssertTrue(exampleRecords.allSatisfy { ($0.hiddenInHistory ?? false) == true })

    let visibleHistoryDescriptor = FetchDescriptor<ClipRecord>(
      predicate: #Predicate { record in
        (record.hiddenInHistory ?? false) == false
      }
    )
    let visibleHistoryRecords = try modelContext.fetch(visibleHistoryDescriptor)
    XCTAssertFalse(visibleHistoryRecords.isEmpty)
    XCTAssertTrue(visibleHistoryRecords.allSatisfy { $0.space == nil })
  }

  private func makeModelContainer() throws -> ModelContainer {
    let schema = Schema([ClipRecord.self, ClipSpace.self, FileRecord.self, UsageEvent.self])
    let configuration = ModelConfiguration(
      "SeedDataServiceTests-\(UUID().uuidString)",
      schema: schema,
      isStoredInMemoryOnly: true
    )
    return try ModelContainer(for: schema, configurations: configuration)
  }
}
