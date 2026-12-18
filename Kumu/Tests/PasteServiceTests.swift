import AppKit
import XCTest

@testable import Kumu

final class PasteServiceTests: XCTestCase {

  private let sut = PasteService()

  func testTextRecordSupportsPlainTextPaste() {
    let record = ClipRecord(type: .text, text: "Hello Kumu")

    XCTAssertEqual(sut.plainTextContent(for: record), "Hello Kumu")
    XCTAssertTrue(sut.canPasteAsPlainText(record))
  }

  func testEmptyTextRecordStillSupportsPlainTextPaste() {
    let record = ClipRecord(type: .text, text: "")

    XCTAssertEqual(sut.plainTextContent(for: record), "")
    XCTAssertTrue(sut.canPasteAsPlainText(record))
  }

  func testRichTextRecordUsesStoredPlainText() {
    let record = ClipRecord(
      type: .richText,
      text: "Plain text",
      richText: "<b>Plain text</b>",
      richTextFormat: .html
    )

    XCTAssertEqual(sut.plainTextContent(for: record), "Plain text")
    XCTAssertTrue(sut.canPasteAsPlainText(record))
  }

  func testFilesRecordUsesJoinedPathsAsPlainText() {
    let record = ClipRecord(
      type: .files,
      files: [
        FileRecord(path: "/tmp/one.txt"),
        FileRecord(path: "/tmp/two.txt"),
      ]
    )

    XCTAssertEqual(sut.plainTextContent(for: record), "/tmp/one.txt\n/tmp/two.txt")
    XCTAssertTrue(sut.canPasteAsPlainText(record))
  }

  func testVideoRecordUsesFilePathAsPlainText() {
    let record = ClipRecord(
      type: .video,
      files: [
        FileRecord(path: "/tmp/movie.mp4")
      ]
    )

    XCTAssertEqual(sut.plainTextContent(for: record), "/tmp/movie.mp4")
    XCTAssertTrue(sut.canPasteAsPlainText(record))
  }

  func testImageRecordDoesNotSupportPlainTextPaste() {
    let record = ClipRecord(type: .image)

    XCTAssertNil(sut.plainTextContent(for: record))
    XCTAssertFalse(sut.canPasteAsPlainText(record))
  }

  func testCopyToPasteboardDoesNotRequireAccessibilityPermissionForText() throws {
    try XCTSkipIf(
      AccessibilityPermissionService.shared.checkAccessibilityPermission(),
      "This regression only exercises the no-accessibility-permission path."
    )
    let record = ClipRecord(type: .text, text: "Copy without paste permission")

    XCTAssertTrue(sut.copyToPasteboard(record))
    XCTAssertEqual(NSPasteboard.general.string(forType: .string), "Copy without paste permission")
  }

  @MainActor
  func testCopyMissingImageShowsToastAndPreservesExistingPasteboard() {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString("Existing clipboard text", forType: .string)

    let appState = AppState()
    let service = PasteService()
    service.appState = appState

    let missingPath = NSTemporaryDirectory() + "nonexistent-\(UUID().uuidString).png"
    let record = ClipRecord(type: .image, imageFilePath: missingPath)

    XCTAssertFalse(service.copyToPasteboard(record))
    XCTAssertEqual(appState.toastMessage, L10n.shared["paste.error.image_unreadable"])
    XCTAssertEqual(pasteboard.string(forType: .string), "Existing clipboard text")
    appState.dismissToast()
  }

  @MainActor
  func testCopyMissingFilesShowsToastAndPreservesExistingPasteboard() {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString("Existing clipboard text", forType: .string)

    let appState = AppState()
    let service = PasteService()
    service.appState = appState

    let missingPath = NSTemporaryDirectory() + "nonexistent-\(UUID().uuidString).pdf"
    let record = ClipRecord(type: .files, files: [FileRecord(path: missingPath)])

    XCTAssertFalse(service.copyToPasteboard(record))
    XCTAssertEqual(appState.toastMessage, L10n.shared["paste.error.files_unreadable"])
    XCTAssertEqual(pasteboard.string(forType: .string), "Existing clipboard text")
    appState.dismissToast()
  }
}
