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

  func testHTMLRichTextRecordProvidesHTMLAndInternalPayload() async {
    let record = ClipRecord(
      type: .richText,
      richText: "<p>Hello Kumu</p>",
      richTextFormat: .html
    )

    let provider = ClipRecordDragItemProvider.make(for: record)

    XCTAssertNotNil(provider)
    XCTAssertTrue(provider?.hasItemConformingToTypeIdentifier(UTType.html.identifier) == true)
    XCTAssertTrue(
      provider?.hasItemConformingToTypeIdentifier(ClipRecordInternalDrag.recordType.identifier)
        == true
    )

    guard let provider else {
      XCTFail("NSItemProvider 不应为空")
      return
    }

    let recordID = await ClipRecordInternalDrag.loadRecordID(from: provider)

    XCTAssertEqual(recordID, record.id)
  }

  func testLinkRecordProvidesURLAndPlainText() {
    let record = ClipRecord(type: .link, text: Constants.githubRepositoryURL.absoluteString)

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

    guard let provider else {
      XCTFail("NSItemProvider 不应为空")
      return
    }

    let recordID = await ClipRecordInternalDrag.loadRecordID(from: provider)

    XCTAssertEqual(recordID, record.id)
  }
}
