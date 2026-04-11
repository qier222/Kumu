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
