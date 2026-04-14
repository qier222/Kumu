import AppKit
import XCTest

@testable import Kumu

final class LinkFaviconFileStorageTests: XCTestCase {
  func testSaveLoadAndDeleteFavicon() throws {
    let rootDirectory = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString, isDirectory: true)
    let storage = LinkFaviconFileStorage(rootDirectory: rootDirectory)
    let recordID = UUID()
    let image = try makeImage()

    let savedPath = storage.saveFavicon(image, for: recordID)

    XCTAssertNotNil(savedPath)
    XCTAssertTrue(FileManager.default.fileExists(atPath: savedPath ?? ""))
    XCTAssertNotNil(storage.loadFavicon(path: savedPath ?? ""))

    storage.deleteFavicon(for: recordID)

    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: rootDirectory.appendingPathComponent(recordID.uuidString).path
      )
    )
  }

  private func makeImage() throws -> NSImage {
    let size = NSSize(width: 16, height: 16)
    let image = NSImage(size: size)

    image.lockFocus()
    defer { image.unlockFocus() }

    guard let context = NSGraphicsContext.current?.cgContext else {
      throw NSError(domain: "LinkFaviconFileStorageTests", code: 1)
    }

    context.setFillColor(NSColor.systemBlue.cgColor)
    context.fill(CGRect(origin: .zero, size: size))
    return image
  }
}
