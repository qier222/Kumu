import XCTest

@testable import Kumu

final class ClipRecordDetailSupportTests: XCTestCase {

  func testImageOriginalFileReferenceKeepsSecurityScopedBookmark() {
    let imageURL = URL(fileURLWithPath: NSTemporaryDirectory())
      .appendingPathComponent(UUID().uuidString)
      .appendingPathExtension("png")
    let bookmarkData = Data([1, 2, 3])
    let record = ClipRecord(
      type: .image,
      imageFilePath: imageURL.path,
      imageSecurityScopedBookmarkData: bookmarkData
    )

    let reference = ClipRecordDetailImageSource.originalFileReference(for: record)

    XCTAssertEqual(reference?.path, FileUtils.normalizedFileURL(fromPath: imageURL.path).path)
    XCTAssertEqual(reference?.securityScopedBookmarkData, bookmarkData)
  }

  func testAppManagedImageDoesNotExposeFinderAction() {
    let imagePath = Constants.appSupportURL
      .appendingPathComponent("PasteboardImages")
      .appendingPathComponent("example.png")
      .path
    let record = ClipRecord(type: .image, imageFilePath: imagePath)

    XCTAssertNil(ClipRecordDetailImageSource.originalFileReference(for: record))
    XCTAssertNil(ClipRecordDetailAction.make(for: record))
  }

  func testColorInfoUsesStoredTextAndFormat() {
    let record = ClipRecord(
      type: .color,
      text: "hsl(210 65% 48%)",
      color: "rgba(43, 122, 202, 1)",
      colorFormat: .hsl
    )

    XCTAssertEqual(
      ClipRecordDetailFooterFormatter.colorInfo(for: record),
      ["HSL", "hsl(210 65% 48%)"]
    )
  }

  func testColorInfoUsesColorFormatDisplayName() {
    let record = ClipRecord(
      type: .color,
      text: "oklab(0.55 -0.03 -0.12)",
      color: "rgba(43, 122, 202, 1)",
      colorFormat: .oklab
    )

    XCTAssertEqual(
      ClipRecordDetailFooterFormatter.colorInfo(for: record),
      ["OKLab", "oklab(0.55 -0.03 -0.12)"]
    )
  }
}
