import AppKit
import XCTest

@testable import Kumu

final class PasteboardSnapshotResolverTests: XCTestCase {

  func testPlainTextItemIsNotRecognizedAsFileURL() throws {
    let item = NSPasteboardItem()
    XCTAssertTrue(item.setString("/en", forType: .string))

    let urls = PasteboardSnapshotResolver.explicitExistingFileURLs(from: [item])

    XCTAssertTrue(urls.isEmpty)
  }

  func testExplicitExistingFileURLIsRecognized() throws {
    let fileURL = try makeTemporaryFileURL()
    let item = NSPasteboardItem()
    XCTAssertTrue(item.setString(fileURL.absoluteString, forType: .fileURL))

    let urls = PasteboardSnapshotResolver.explicitExistingFileURLs(from: [item])

    XCTAssertEqual(urls, [fileURL.standardizedFileURL.resolvingSymlinksInPath()])
  }

  func testMissingFileURLIsIgnored() {
    let fileURL = URL(fileURLWithPath: NSTemporaryDirectory())
      .appendingPathComponent(UUID().uuidString)
    let item = NSPasteboardItem()
    XCTAssertTrue(item.setString(fileURL.absoluteString, forType: .fileURL))

    let urls = PasteboardSnapshotResolver.explicitExistingFileURLs(from: [item])

    XCTAssertTrue(urls.isEmpty)
  }

  func testRemoteClipboardTypeIsRecognizedFromPasteboardTypes() {
    let isRemoteClipboard = PasteboardSnapshotResolver.isRemoteClipboard(
      pasteboardTypes: [PasteboardSnapshotResolver.remoteClipboardType],
      items: []
    )

    XCTAssertTrue(isRemoteClipboard)
  }

  func testRemoteClipboardTypeIsRecognizedFromPasteboardItems() {
    let item = NSPasteboardItem()
    XCTAssertTrue(
      item.setData(Data([1]), forType: PasteboardSnapshotResolver.remoteClipboardType))

    let isRemoteClipboard = PasteboardSnapshotResolver.isRemoteClipboard(
      pasteboardTypes: [],
      items: [item]
    )

    XCTAssertTrue(isRemoteClipboard)
  }

  func testRegularPasteboardTypesAreNotRecognizedAsRemoteClipboard() {
    let item = NSPasteboardItem()
    XCTAssertTrue(item.setString("Kumu", forType: .string))

    let isRemoteClipboard = PasteboardSnapshotResolver.isRemoteClipboard(
      pasteboardTypes: [.string],
      items: [item]
    )

    XCTAssertFalse(isRemoteClipboard)
  }

  func testFirstStringDoesNotReadItemsWithoutRequestedType() {
    let item = TrackingPasteboardItem(types: [.fileURL], stringValue: "not text")

    let text = PasteboardSnapshotResolver.firstString(for: .string, in: [item])

    XCTAssertNil(text)
    XCTAssertFalse(item.didRequestString)
  }

  func testFirstStringReturnsFirstAdvertisedString() {
    let fileItem = TrackingPasteboardItem(types: [.fileURL], stringValue: nil)
    let textItem = TrackingPasteboardItem(types: [.string], stringValue: "Kumu")

    let text = PasteboardSnapshotResolver.firstString(for: .string, in: [fileItem, textItem])

    XCTAssertEqual(text, "Kumu")
    XCTAssertFalse(fileItem.didRequestString)
    XCTAssertTrue(textItem.didRequestString)
  }

  func testResolvedContentKeepsFilePriorityWithoutReadingText() throws {
    let fileURL = try makeTemporaryFileURL()
    let fileItem = NSPasteboardItem()
    XCTAssertTrue(fileItem.setString(fileURL.absoluteString, forType: .fileURL))
    let textItem = TrackingPasteboardItem(types: [.string], stringValue: "fallback")

    let content = PasteboardSnapshotResolver.resolvedContent(from: [fileItem, textItem])

    guard let content, case .files(let urls) = content else {
      return XCTFail("Expected files to win pasteboard precedence")
    }
    XCTAssertEqual(urls, [fileURL.standardizedFileURL.resolvingSymlinksInPath()])
    XCTAssertFalse(textItem.didRequestString)
  }

  func testResolvedContentFallsBackFromMissingFileToText() {
    let missingFileURL = URL(fileURLWithPath: NSTemporaryDirectory())
      .appendingPathComponent(UUID().uuidString)
    let fileItem = NSPasteboardItem()
    XCTAssertTrue(fileItem.setString(missingFileURL.absoluteString, forType: .fileURL))
    let textItem = NSPasteboardItem()
    XCTAssertTrue(textItem.setString("fallback", forType: .string))

    let content = PasteboardSnapshotResolver.resolvedContent(from: [fileItem, textItem])

    guard let content, case .text(let value, _, _) = content else {
      return XCTFail("Expected text fallback")
    }
    XCTAssertEqual(value, "fallback")
  }

  func testLowerPriorityTextIsReadOnlyWhenFallbackIsRequested() {
    let imageItem = NSPasteboardItem()
    XCTAssertTrue(imageItem.setData(Data([1, 2, 3]), forType: .tiff))
    let textItem = TrackingPasteboardItem(types: [.string], stringValue: "fallback")

    let primary = PasteboardSnapshotResolver.resolvedContent(from: [imageItem, textItem])
    guard let primary, case .image = primary else {
      return XCTFail("Expected advertised image to win initially")
    }
    XCTAssertFalse(textItem.didRequestString)

    let fallback = PasteboardSnapshotResolver.resolvedContent(
      from: [imageItem, textItem],
      considering: [.text]
    )
    guard let fallback, case .text(let value, _, _) = fallback else {
      return XCTFail("Expected text fallback")
    }
    XCTAssertEqual(value, "fallback")
    XCTAssertTrue(textItem.didRequestString)
  }

  func testRichTextIsReadOnlyFromWinningPlainTextItem() {
    let firstItem = NSPasteboardItem()
    XCTAssertTrue(firstItem.setString("first", forType: .string))
    let secondItem = NSPasteboardItem()
    XCTAssertTrue(secondItem.setString("second", forType: .string))
    XCTAssertTrue(secondItem.setString("{\\rtf1 second}", forType: .rtf))

    let content = PasteboardSnapshotResolver.resolvedContent(from: [firstItem, secondItem])

    guard let content, case .text(let value, let richText, let format) = content else {
      return XCTFail("Expected text content")
    }
    XCTAssertEqual(value, "first")
    XCTAssertNil(richText)
    XCTAssertNil(format)
  }

  func testTransientAndConcealedTypesAreDetected() {
    let transientItem = NSPasteboardItem()
    XCTAssertTrue(
      transientItem.setData(Data([1]), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
    )
    XCTAssertTrue(
      PasteboardSnapshotResolver.isTransientOrConcealed(
        pasteboardTypes: [],
        items: [transientItem]
      )
    )
    XCTAssertTrue(
      PasteboardSnapshotResolver.isTransientOrConcealed(
        pasteboardTypes: [NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")],
        items: []
      )
    )
    XCTAssertFalse(
      PasteboardSnapshotResolver.isTransientOrConcealed(
        pasteboardTypes: [.string],
        items: []
      )
    )
  }

  private func makeTemporaryFileURL() throws -> URL {
    let fileURL = URL(fileURLWithPath: NSTemporaryDirectory())
      .appendingPathComponent(UUID().uuidString)
      .appendingPathExtension("txt")
    let content = Data("Kumu".utf8)
    try content.write(to: fileURL)
    addTeardownBlock {
      try? FileManager.default.removeItem(at: fileURL)
    }
    return fileURL
  }
}

private final class TrackingPasteboardItem: NSPasteboardItem {
  private let advertisedTypes: [NSPasteboard.PasteboardType]
  private let stringValue: String?
  private(set) var didRequestString = false

  init(types: [NSPasteboard.PasteboardType], stringValue: String?) {
    self.advertisedTypes = types
    self.stringValue = stringValue
    super.init()
  }

  required init?(pasteboardPropertyList propertyList: Any, ofType type: NSPasteboard.PasteboardType) {
    self.advertisedTypes = [type]
    self.stringValue = propertyList as? String
    super.init(pasteboardPropertyList: propertyList, ofType: type)
  }

  override var types: [NSPasteboard.PasteboardType] {
    advertisedTypes
  }

  override func string(forType type: NSPasteboard.PasteboardType) -> String? {
    didRequestString = true
    return stringValue
  }
}
