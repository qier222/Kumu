import UniformTypeIdentifiers
import XCTest

@testable import Kumu

final class ClipRecordDragItemProviderTests: XCTestCase {

  func testTextRecordProvidesPlainText() {
    let record = ClipRecord(type: .text, text: "Hello Kumu")

    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) == true)
    XCTAssertTrue(
      provider?.hasItemConformingToTypeIdentifier(ClipRecordInternalDrag.recordType.identifier)
        == true
    )
  }

  func testRichTextRecordProvidesRTFAndPlainText() {
    let record = ClipRecord(
      type: .richText,
      text: "Hello Kumu",
      richText: "{\\rtf1\\ansi Hello Kumu}",
      richTextFormat: .rtf
    )

    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.rtf.identifier) == true)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) == true)
    XCTAssertTrue(
      provider?.hasItemConformingToTypeIdentifier(ClipRecordInternalDrag.recordType.identifier)
        == true
    )
  }

  func testLinkRecordProvidesURLAndPlainText() {
    let record = ClipRecord(type: .link, text: Constants.websiteURL.absoluteString)

    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.url.identifier) == true)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) == true)
    XCTAssertTrue(
      provider?.hasItemConformingToTypeIdentifier(ClipRecordInternalDrag.recordType.identifier)
        == true
    )
  }

  func testInternalDragPayloadCanRoundTripRecordID() async {
    let record = ClipRecord(type: .text, text: "Hello Kumu")
    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)

    let recordID = await provider.flatMap {
      await ClipRecordInternalDrag.loadRecordID(from: $0)
    }

    XCTAssertEqual(recordID, record.id)
  }
}
