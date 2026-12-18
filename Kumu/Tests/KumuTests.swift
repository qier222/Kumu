import Foundation
import SwiftData
import XCTest

@testable import Kumu

final class KumuTests: XCTestCase {
  func test_twoPlusTwo_isFour() {
    XCTAssertEqual(2 + 2, 4)
  }

  func testHorizontalCardCountIsClampedBetweenOneAndFive() {
    XCTAssertEqual(MainWindowManager.horizontalCardCount(forScreenWidth: 0), 1)
    XCTAssertEqual(MainWindowManager.horizontalCardCount(forScreenWidth: 100), 1)
    XCTAssertEqual(MainWindowManager.horizontalCardCount(forScreenWidth: 5000), 5)
  }

  func testFileIconProviderMapsKnownExtensionsAndFallsBackToDocument() {
    XCTAssertEqual(FileIconProvider.icon(for: "PNG"), "photo")
    XCTAssertEqual(FileIconProvider.icon(for: "pdf"), "book.closed")
    XCTAssertEqual(FileIconProvider.icon(for: "md"), "text.document")
    XCTAssertEqual(FileIconProvider.icon(for: "docx"), "richtext.page")
    XCTAssertEqual(FileIconProvider.icon(for: "mp3"), "waveform")
    XCTAssertEqual(FileIconProvider.icon(for: "mkv"), "film")
    XCTAssertEqual(FileIconProvider.icon(for: "zip"), "zipper.page")
    XCTAssertEqual(FileIconProvider.icon(for: "directory"), "folder")
    XCTAssertEqual(FileIconProvider.icon(for: "unknownext"), "document")
    XCTAssertEqual(FileIconProvider.icon(for: nil), "document")
  }

  func testDirectorySizeCountsRegularFilesOnly() throws {
    let tempDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("kumu-dir-size-\(UUID().uuidString)", isDirectory: true)
    let nestedDir = tempDir.appendingPathComponent("nested", isDirectory: true)
    try FileManager.default.createDirectory(at: nestedDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    try Data(repeating: 0xAA, count: 120).write(to: tempDir.appendingPathComponent("a.bin"))
    try Data(repeating: 0xBB, count: 80).write(to: nestedDir.appendingPathComponent("b.bin"))

    let totalSize = try FileUtils.directorySize(at: tempDir)
    XCTAssertEqual(totalSize, 200)
  }

  func testUsageStatsSinglePassSummaryMatchesExpectedAggregations() async throws {
    let schema = Schema([ClipRecord.self, ClipSpace.self, FileRecord.self, UsageEvent.self])
    let configuration = ModelConfiguration(
      "UsageStatsTests-\(UUID().uuidString)",
      schema: schema,
      isStoredInMemoryOnly: true
    )
    let container = try ModelContainer(for: schema, configurations: configuration)
    let service = UsageStatsStorageService(modelContainer: container)

    await service.recordCopy(source: .safari, contentType: .text)
    await service.recordCopy(source: .safari, contentType: .link)
    await service.recordCopy(source: .terminal, contentType: .text)
    await service.recordPaste(
      target: UsageAppTarget(name: "Xcode", bundleId: "com.apple.dt.Xcode"),
      contentType: .text
    )
    await service.recordWindowOpen()
    await service.recordSearch()

    let summary = try await service.cumulativeSummary()
    XCTAssertNotNil(summary.firstRecordedAt)
    XCTAssertEqual(summary.copyCount, 3)
    XCTAssertEqual(summary.pasteCount, 1)
    XCTAssertEqual(summary.windowOpenCount, 1)
    XCTAssertEqual(summary.searchCount, 1)
    XCTAssertEqual(summary.activeDaysCount, 1)
    XCTAssertEqual(summary.copySourceAppsTop10.first?.appName, "Safari")
    XCTAssertEqual(summary.copySourceAppsTop10.first?.count, 2)
    XCTAssertEqual(summary.pasteTargetAppsTop10.first?.appName, "Xcode")
    XCTAssertEqual(summary.copyTypeDistribution.first?.contentType, .text)
    XCTAssertEqual(summary.copyTypeDistribution.first?.count, 2)
    XCTAssertEqual(summary.peakActivityDay?.count, 4)
  }

  @MainActor
  func testAppStateToastAutoDismissesAndResetsTimerOnRepeatedCalls() async throws {
    let appState = AppState()

    appState.showToast("First error", duration: .milliseconds(120))
    XCTAssertEqual(appState.toastMessage, "First error")

    try await Task.sleep(for: .milliseconds(70))
    appState.showToast("Second error", duration: .milliseconds(150))
    XCTAssertEqual(appState.toastMessage, "Second error")

    // After first timer would have expired, second toast should still be visible
    try await Task.sleep(for: .milliseconds(70))
    XCTAssertEqual(appState.toastMessage, "Second error")

    // After second timer expires, toast should auto-dismiss
    try await Task.sleep(for: .milliseconds(130))
    XCTAssertNil(appState.toastMessage)
  }

  func testAppStateInMemoryFallbackBannerVisibilityAndDismissal() {
    let appState = AppState()
    XCTAssertFalse(appState.shouldShowInMemoryFallbackBanner)

    appState.isUsingInMemoryFallbackStore = true
    XCTAssertTrue(appState.shouldShowInMemoryFallbackBanner)

    appState.dismissInMemoryFallbackBanner()
    XCTAssertFalse(appState.shouldShowInMemoryFallbackBanner)
  }

  func testClipRecordPaginationLimitsFetchAndSearchFindsOlderRecordsBeyondFirstPage() throws {
    let schema = Schema([ClipRecord.self, ClipSpace.self, FileRecord.self, UsageEvent.self])
    let configuration = ModelConfiguration(
      "PaginationTests-\(UUID().uuidString)",
      schema: schema,
      isStoredInMemoryOnly: true
    )
    let container = try ModelContainer(for: schema, configurations: configuration)
    let context = ModelContext(container)

    let baseDate = Date(timeIntervalSince1970: 1_700_000_000)
    try context.transaction {
      for index in 0..<350 {
        let timestamp = baseDate.addingTimeInterval(TimeInterval(index))
        let text = index == 10 ? "ancient-needle-record" : "clip-item-\(index)"
        let record = ClipRecord(
          type: .text,
          createdAt: timestamp,
          lastPasteAt: timestamp,
          text: text
        )
        context.insert(record)
      }
    }

    // Page 1 fetches fetchLimit + 1 (151) to detect hasMoreRecords without loading all 350
    let page1Descriptor = ClipRecordListQueryBuilder.makeFetchDescriptor(
      selectedSpaceID: historyClipSpace.id,
      searchQuery: "",
      fetchLimit: 150
    )
    let page1Results = try context.fetch(page1Descriptor)
    XCTAssertEqual(page1Results.count, 151)
    XCTAssertEqual(page1Results.first?.text, "clip-item-349")

    // Search must still find older record #10 that sits beyond page 1
    let searchDescriptor = ClipRecordListQueryBuilder.makeFetchDescriptor(
      selectedSpaceID: historyClipSpace.id,
      searchQuery: "ancient-needle",
      fetchLimit: 150
    )
    let searchResults = try context.fetch(searchDescriptor)
    XCTAssertEqual(searchResults.count, 1)
    XCTAssertEqual(searchResults.first?.text, "ancient-needle-record")

    // Full page beyond total count returns all 350 with no overflow sentinel
    let allDescriptor = ClipRecordListQueryBuilder.makeFetchDescriptor(
      selectedSpaceID: historyClipSpace.id,
      searchQuery: "",
      fetchLimit: 450
    )
    let allResults = try context.fetch(allDescriptor)
    XCTAssertEqual(allResults.count, 350)
  }

  func testL10nHasCompleteKeyAndFormatSpecifierParityAcrossAllSupportedLanguages() throws {
    let expectedCodes = Set(
      LanguageService.Language.allCases
        .filter { $0 != .system }
        .map(\.rawValue)
    )
    XCTAssertEqual(Set(L10n.supportedLanguages), expectedCodes)
    XCTAssertEqual(Set(L10n.strings.keys), expectedCodes)

    let english = try XCTUnwrap(L10n.strings["en"])
    let englishKeys = Set(english.keys)
    XCTAssertFalse(englishKeys.isEmpty)

    let specifierRegex = try NSRegularExpression(pattern: #"%(?:\d+\$)?(?:lld|ld|d|@)"#)
    func formatSpecifiers(in value: String) -> [String] {
      let range = NSRange(value.startIndex..., in: value)
      return specifierRegex.matches(in: value, range: range).compactMap { match in
        Range(match.range, in: value).map { String(value[$0]) }
      }.sorted()
    }

    for languageCode in L10n.supportedLanguages {
      let table = try XCTUnwrap(L10n.strings[languageCode], "Missing table for \(languageCode)")
      XCTAssertEqual(
        Set(table.keys),
        englishKeys,
        "Key mismatch for language \(languageCode)"
      )

      for (key, englishValue) in english {
        let localizedValue = try XCTUnwrap(table[key], "Missing \(languageCode)[\(key)]")
        XCTAssertFalse(
          localizedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          "Empty value for \(languageCode)[\(key)]"
        )
        XCTAssertEqual(
          formatSpecifiers(in: localizedValue),
          formatSpecifiers(in: englishValue),
          "Format specifier mismatch for \(languageCode)[\(key)]"
        )
      }
    }
  }

  func testL10nSystemLanguageResolutionHandlesRegionalAndTraditionalChineseTags() {
    XCTAssertEqual(L10n.resolveSystemLanguage(from: ["zh-Hant-TW"]), "zh-Hant")
    XCTAssertEqual(L10n.resolveSystemLanguage(from: ["zh-HK"]), "zh-Hant")
    XCTAssertEqual(L10n.resolveSystemLanguage(from: ["zh-Hans-CN"]), "zh")
    XCTAssertEqual(L10n.resolveSystemLanguage(from: ["pt-BR"]), "pt")
    XCTAssertEqual(L10n.resolveSystemLanguage(from: ["fr-CA"]), "fr")
    XCTAssertEqual(L10n.resolveSystemLanguage(from: ["xx-YY", "tr-TR"]), "tr")
    XCTAssertEqual(L10n.resolveSystemLanguage(from: ["xx-YY"]), "en")
  }

  @MainActor
  func testSpaceTabContextMenuBuilderCreatesHistoryAndCollectionMenus() {
    let appState = AppState()

    let historyMenu = SpaceTabItemContextMenuBuilder.makeMenu(
      space: historyClipSpace,
      appState: appState,
      onRename: {},
      onChooseEmoji: {}
    )
    XCTAssertEqual(historyMenu.items.count, 1)
    XCTAssertEqual(historyMenu.items[0].title, L10n.shared["menu.erase_history"])

    var didRename = false
    var didChooseEmoji = false
    let customSpace = ClipSpace(name: "Prompts", icon: "✨")
    let customMenu = SpaceTabItemContextMenuBuilder.makeMenu(
      space: customSpace,
      appState: appState,
      onRename: { didRename = true },
      onChooseEmoji: { didChooseEmoji = true }
    )
    XCTAssertEqual(customMenu.items.count, 4)
    XCTAssertEqual(customMenu.items[0].title, L10n.shared["menu.rename"])
    XCTAssertEqual(customMenu.items[1].title, L10n.shared["menu.change_emoji"])
    XCTAssertTrue(customMenu.items[2].isSeparatorItem)
    XCTAssertEqual(customMenu.items[3].title, L10n.shared["menu.delete"])

    if let renameAction = customMenu.items[0].action {
      _ = (customMenu.items[0].target as AnyObject?)?.perform(renameAction)
    }
    if let emojiAction = customMenu.items[1].action {
      _ = (customMenu.items[1].target as AnyObject?)?.perform(emojiAction)
    }
    XCTAssertTrue(didRename)
    XCTAssertTrue(didChooseEmoji)
  }
}
