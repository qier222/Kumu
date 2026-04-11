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
