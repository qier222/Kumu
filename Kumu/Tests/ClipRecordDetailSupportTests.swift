import AppKit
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

  func testRichTextBackgroundUsesRTFBackgroundAttribute() {
    let rtf = "{\\rtf1\\ansi{\\colortbl;\\red255\\green246\\blue210;}\\pard\\cb1 Hello Kumu}"

    let color = ClipRecordRichTextBackgroundResolver.backgroundColor(for: rtf, format: .rtf)

    assertColor(color, red: 255, green: 246, blue: 210)
  }

  func testVSCodeUsesMonospacedSourceRendering() {
    XCTAssertTrue(MonospacedApps.isMonospaced(bundleId: "com.microsoft.VSCode"))
    XCTAssertFalse(MonospacedApps.isMonospaced(bundleId: "com.apple.TextEdit"))
  }

  func testPlainTextDetailFontResolverUsesMonospacedFontForCodeEditors() {
    let font = ClipRecordDetailPlainTextFontResolver.font(
      isMonospaced: MonospacedApps.isMonospaced(bundleId: "com.microsoft.VSCode")
    )

    XCTAssertTrue(isFixedPitchFont(font))
  }

  func testPlainTextDetailFontResolverUsesProportionalFontByDefault() {
    let font = ClipRecordDetailPlainTextFontResolver.font(
      isMonospaced: MonospacedApps.isMonospaced(bundleId: "com.apple.TextEdit")
    )

    XCTAssertFalse(isFixedPitchFont(font))
  }

  func testRichTextFontResolverUsesMonospacedFontForCodeEditors() {
    let source = NSAttributedString(
      string: "let answer = 42",
      attributes: [.font: NSFont.systemFont(ofSize: 14)]
    )

    let result = ClipRecordRichTextFontResolver.systemFontAttributedString(
      from: source,
      isMonospaced: true
    )

    let font = result.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
    XCTAssertTrue(font.map(isFixedPitchFont) ?? false)
  }

  func testRichTextFontResolverUsesProportionalFontByDefault() {
    let source = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.font: NSFont.systemFont(ofSize: 14)]
    )

    let result = ClipRecordRichTextFontResolver.systemFontAttributedString(
      from: source,
      isMonospaced: false
    )

    let font = result.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
    XCTAssertFalse(font.map(isFixedPitchFont) ?? true)
  }

  func testRichTextBackgroundUsesHTMLBodyBackground() {
    let html = """
      <html>
      <body style="background-color: rgb(20, 30, 40);">
        <p>Hello Kumu</p>
      </body>
      </html>
      """

    let color = ClipRecordRichTextBackgroundResolver.backgroundColor(for: html, format: .html)

    assertColor(color, red: 20, green: 30, blue: 40)
  }

  func testRichTextBackgroundUsesHTMLPageStyleBackground() {
    let html = """
      <html>
      <head>
        <style>html, body { background: rgba(12, 34, 56, 0.5); }</style>
      </head>
      <body><p>Hello Kumu</p></body>
      </html>
      """

    let color = ClipRecordRichTextBackgroundResolver.backgroundColor(for: html, format: .html)

    assertColor(color, red: 12, green: 34, blue: 56, alpha: 0.5)
  }

  func testRichTextBackgroundUsesDominantHTMLWrapperBackground() {
    let html = """
      <div style="background: #f4e2aa;">
        <p>Hello Kumu</p>
      </div>
      """

    let color = ClipRecordRichTextBackgroundResolver.backgroundColor(for: html, format: .html)

    assertColor(color, red: 244, green: 226, blue: 170)
  }

  func testRichTextBackgroundIgnoresSmallHTMLHighlights() {
    let html = """
      <p>Hello <span style="background-color: rgb(255, 0, 0);">Kumu</span> background</p>
      """

    let color = ClipRecordRichTextBackgroundResolver.backgroundColor(for: html, format: .html)

    XCTAssertNil(color)
  }

  func testRichTextResolvedBackgroundAddsReadabilityBackgroundForDarkForeground() {
    let attributedString = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.foregroundColor: NSColor.black]
    )

    let background = ClipRecordRichTextBackgroundResolver.resolvedBackground(
      for: attributedString,
      richText: "<p>Hello Kumu</p>",
      format: .html
    )

    XCTAssertTrue(background?.usesReadabilityBackground ?? false)
    XCTAssertEqual(background?.color.redComponent ?? 0, 0.97, accuracy: 0.001)
    XCTAssertEqual(background?.color.greenComponent ?? 0, 0.97, accuracy: 0.001)
    XCTAssertEqual(background?.color.blueComponent ?? 0, 0.97, accuracy: 0.001)
  }

  func testRichTextResolvedBackgroundPrefersExplicitBackground() {
    let attributedString = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.foregroundColor: NSColor.white]
    )

    let background = ClipRecordRichTextBackgroundResolver.resolvedBackground(
      for: attributedString,
      richText: #"<body style="background-color: rgb(20, 30, 40);">Hello Kumu</body>"#,
      format: .html
    )

    XCTAssertFalse(background?.usesReadabilityBackground ?? true)
    assertColor(background?.color, red: 20, green: 30, blue: 40)
  }

  private func assertColor(
    _ color: NSColor?,
    red: CGFloat,
    green: CGFloat,
    blue: CGFloat,
    alpha: CGFloat = 1,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    guard let color else {
      XCTFail("Expected color", file: file, line: line)
      return
    }

    XCTAssertEqual(color.redComponent, red / 255, accuracy: 0.001, file: file, line: line)
    XCTAssertEqual(color.greenComponent, green / 255, accuracy: 0.001, file: file, line: line)
    XCTAssertEqual(color.blueComponent, blue / 255, accuracy: 0.001, file: file, line: line)
    XCTAssertEqual(color.alphaComponent, alpha, accuracy: 0.001, file: file, line: line)
  }

  private func isFixedPitchFont(_ font: NSFont) -> Bool {
    NSFontManager.shared.traits(of: font).contains(.fixedPitchFontMask)
  }
}
