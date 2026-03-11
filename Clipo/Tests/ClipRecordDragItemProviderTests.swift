import UniformTypeIdentifiers
import XCTest

@testable import Clipo

final class ClipRecordDragItemProviderTests: XCTestCase {

  func testTextRecordProvidesPlainText() {
    let record = ClipRecord(type: .text, text: "Hello Clipo")

    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) == true)
  }

  func testRichTextRecordProvidesRTFAndPlainText() {
    let record = ClipRecord(
      type: .richText,
      text: "Hello Clipo",
      richText: "{\\rtf1\\ansi Hello Clipo}",
      richTextFormat: .rtf
    )

    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.rtf.identifier) == true)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) == true)
  }

  func testLinkRecordProvidesURLAndPlainText() {
    let record = ClipRecord(type: .link, text: "https://getclipo.com")

    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.url.identifier) == true)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) == true)
  }
}
