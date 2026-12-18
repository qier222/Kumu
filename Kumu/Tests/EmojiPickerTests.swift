import XCTest

@testable import Kumu

final class EmojiPickerTests: XCTestCase {
  func testSearchMatchesKeywordWordsWithoutInnerSubstringNoise() {
    let results = searchEmoji(keyword: "cat")

    XCTAssertTrue(results.contains("🐱"))
    XCTAssertFalse(results.contains("🐛"), "cat should not match caterpillar")
    XCTAssertFalse(results.contains("✝"), "cat should not match catholic")
    XCTAssertFalse(results.contains("✅"), "cat should not match verification")
    XCTAssertFalse(results.contains("✈️"), "cat should not match vacation")
    XCTAssertFalse(results.contains("📍"), "cat should not match location")
  }

  private func searchEmoji(
    keyword: String,
    file: StaticString = #filePath,
    line: UInt = #line
  ) -> [String] {
    let expectation = expectation(description: "Search emoji for \(keyword)")
    var receivedResults: [String]?

    EmojiPicker.searchAsync(keyword: keyword) { results in
      receivedResults = results
      expectation.fulfill()
    }

    wait(for: [expectation], timeout: 2)
    return receivedResults ?? []
  }
}
