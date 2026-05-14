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

  func testTextDetailFooterUsesSelectedLanguage() {
    let previousLanguage = L10n.shared.language
    L10n.shared.language = "zh"
    defer { L10n.shared.language = previousLanguage }

    XCTAssertEqual(
      ClipRecordDetailFooterFormatter.textInfo(for: "hello world"),
      ["11 个字符", "2 个词", "1 行"]
    )
  }

  func testFilesDetailFooterUsesSelectedLanguage() {
    let previousLanguage = L10n.shared.language
    L10n.shared.language = "zh"
    defer { L10n.shared.language = previousLanguage }

    let files = [
      FileRecord(path: "/tmp/one.txt", createdAt: Date(timeIntervalSince1970: 1)),
      FileRecord(path: "/tmp/two.txt", createdAt: Date(timeIntervalSince1970: 2)),
    ]

    XCTAssertEqual(ClipRecordDetailFooterFormatter.filesInfo(for: files).first, "2 个文件")
  }

  func testDetailActionTitleUsesSelectedLanguage() {
    let previousLanguage = L10n.shared.language
    L10n.shared.language = "zh"
    defer { L10n.shared.language = previousLanguage }

    let record = ClipRecord(
      type: .files,
      files: [FileRecord(path: "/tmp/example.txt")]
    )

    XCTAssertEqual(ClipRecordDetailAction.make(for: record)?.title, "在 Finder 中显示")
  }

  func testVideoDetailTitleUsesSelectedLanguage() {
    let previousLanguage = L10n.shared.language
    L10n.shared.language = "zh"
    defer { L10n.shared.language = previousLanguage }

    let record = ClipRecord(
      type: .video,
      files: [FileRecord(path: "/tmp/example.mp4")]
    )

    XCTAssertEqual(ClipRecordDetailPresentation.title(for: record), "MP4 视频")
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

  func testRichTextResolvedStyleUsesDominantRTFBackgroundForFooterScheme() throws {
    let rtf = """
      {\\rtf1\\ansi\\ansicpg936\\cocoartf2869
      {\\fonttbl\\f0\\fnil\\fcharset0 Menlo-Bold;\\f1\\fnil\\fcharset0 Menlo-Regular;}
      {\\colortbl;\\red255\\green255\\blue255;\\red155\\green35\\blue147;\\red255\\green255\\blue255;\\red0\\green0\\blue0;}
      {\\*\\expandedcolortbl;;\\csgenericrgb\\c60759\\c13753\\c57628;\\csgenericrgb\\c100000\\c100000\\c100000;\\csgenericrgb\\c0\\c0\\c0\\c85000;}
      \\pard\\partightenfactor0
      \\f0\\b\\fs24 \\cf2 \\cb3 import
      \\f1\\b0 \\cf4  SwiftUI\\
      }
      """
    let resolvedAttributedString = try XCTUnwrap(
      ClipRecordRichTextAttributedStringResolver.attributedString(
        from: rtf,
        format: .rtf
      )
    )

    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: resolvedAttributedString.value,
      richText: rtf,
      format: .rtf,
      documentAttributes: resolvedAttributedString.documentAttributes
    )

    XCTAssertTrue(style.background?.affectsFooterColorScheme ?? false)
    assertColor(style.background?.color, red: 255, green: 255, blue: 255)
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

  func testRichTextFontResolverUsesMonospacedFallbackWhenFontMissing() {
    let source = NSAttributedString(string: "let answer = 42")

    let result = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: source,
      isMonospaced: true
    )

    let font = font(in: result)
    XCTAssertTrue(font.map(isFixedPitchFont) ?? false)
    XCTAssertEqual(font?.pointSize ?? 0, 14, accuracy: 0.001)
  }

  func testRichTextFontResolverUsesProportionalFallbackWhenFontMissing() {
    let source = NSAttributedString(string: "Hello Kumu")

    let result = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: source,
      isMonospaced: false
    )

    let font = font(in: result)
    XCTAssertFalse(font.map(isFixedPitchFont) ?? true)
  }

  func testRichTextFontResolverPreservesConfiguredFont() {
    let configuredFont = NSFont.systemFont(ofSize: 17, weight: .medium)
    let source = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.font: configuredFont]
    )

    let result = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: source,
      isMonospaced: true
    )

    let font = font(in: result)
    XCTAssertEqual(font?.fontName, configuredFont.fontName)
    XCTAssertEqual(font?.pointSize ?? 0, configuredFont.pointSize, accuracy: 0.001)
  }

  func testRichTextFontResolverUsesFallbackForHTMLImporterDefaultFont() throws {
    let importerDefaultFont = try XCTUnwrap(NSFont(name: "Times-Roman", size: 12))
    let source = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.font: importerDefaultFont]
    )

    let result = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: source,
      richText: "<p>Hello Kumu</p>",
      format: .html,
      isMonospaced: false
    )

    let font = try XCTUnwrap(font(in: result))
    XCTAssertFalse(isTimesFont(font))
    XCTAssertFalse(isFixedPitchFont(font))
  }

  func testRichTextFontResolverUsesFallbackForHTMLPreImporterDefaultFont() throws {
    let importerDefaultFont = try XCTUnwrap(NSFont(name: "Courier", size: 13))
    let source = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.font: importerDefaultFont]
    )

    let result = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: source,
      richText: "<pre>Hello Kumu</pre>",
      format: .html,
      isMonospaced: false
    )

    let font = try XCTUnwrap(font(in: result))
    XCTAssertFalse(isFixedPitchFont(font))
  }

  func testRichTextFontResolverPreservesDeclaredHTMLDefaultFamily() throws {
    let declaredFont = try XCTUnwrap(NSFont(name: "Times-Roman", size: 12))
    let source = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.font: declaredFont]
    )

    let result = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: source,
      richText: #"<span style="font-family: Times;">Hello Kumu</span>"#,
      format: .html,
      isMonospaced: false
    )

    let font = font(in: result)
    XCTAssertEqual(font?.fontName, declaredFont.fontName)
  }

  func testRichTextFontResolverUsesFallbackForRTFImporterDefaultFont() throws {
    let importerDefaultFont = try XCTUnwrap(NSFont(name: "Helvetica", size: 12))
    let source = NSAttributedString(
      string: "Hello Kumu",
      attributes: [.font: importerDefaultFont]
    )

    let result = ClipRecordRichTextFontResolver.fallbackFontAttributedString(
      from: source,
      richText: "{\\rtf1\\ansi\\pard Hello Kumu}",
      format: .rtf,
      isMonospaced: true
    )

    let font = font(in: result)
    XCTAssertTrue(font.map(isFixedPitchFont) ?? false)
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

  func testRichTextResolvedStyleUsesAdaptiveDefaultForegroundForUnspecifiedForeground() throws {
    let html = """
      <html>
      <head>
      <meta charset="UTF-8">
      </head>
      <body>

      <h1><span class="s1"><b>. 自动参与 scroll edge effect</b></span></h1>

      </body>
      </html>
      """
    let resolvedAttributedString = try XCTUnwrap(
      ClipRecordRichTextAttributedStringResolver.attributedString(
        from: html,
        format: .html
      )
    )

    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: resolvedAttributedString.value,
      richText: html,
      format: .html,
      documentAttributes: resolvedAttributedString.documentAttributes
    )

    XCTAssertNil(style.background)
    XCTAssertTrue(style.usesAdaptiveDefaultForegroundColor)
  }

  func testRichTextResolvedStyleKeepsReadabilityBackgroundForDeclaredBlackForeground() throws {
    let html = #"<p style="color: black;">Hello Kumu</p>"#
    let resolvedAttributedString = try XCTUnwrap(
      ClipRecordRichTextAttributedStringResolver.attributedString(
        from: html,
        format: .html
      )
    )

    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: resolvedAttributedString.value,
      richText: html,
      format: .html,
      documentAttributes: resolvedAttributedString.documentAttributes
    )

    XCTAssertTrue(style.background?.usesReadabilityBackground ?? false)
    XCTAssertFalse(style.usesAdaptiveDefaultForegroundColor)
    XCTAssertEqual(style.background?.color.redComponent ?? 0, 0.97, accuracy: 0.001)
    XCTAssertEqual(style.background?.color.greenComponent ?? 0, 0.97, accuracy: 0.001)
    XCTAssertEqual(style.background?.color.blueComponent ?? 0, 0.97, accuracy: 0.001)
  }

  func testRichTextResolvedStyleDoesNotUseInlineBackgroundForFooterScheme() throws {
    let html = """
      <meta charset='utf-8'><span style="color: rgb(252, 252, 252); font-family: ui-monospace, SFMono-Regular, &quot;SF Mono&quot;, Menlo, Consolas, &quot;Liberation Mono&quot;, monospace; font-size: 13px; background-color: oklab(0.991063 0.0000452101 0.0000197887 / 0.0470588); display: inline !important; float: none;">ColorUtilsTests</span>
      """
    let resolvedAttributedString = try XCTUnwrap(
      ClipRecordRichTextAttributedStringResolver.attributedString(
        from: html,
        format: .html
      )
    )

    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: resolvedAttributedString.value,
      richText: html,
      format: .html,
      documentAttributes: resolvedAttributedString.documentAttributes
    )

    XCTAssertNotNil(style.background)
    XCTAssertFalse(style.background?.affectsFooterColorScheme ?? true)
    XCTAssertFalse(style.usesAdaptiveDefaultForegroundColor)
  }

  func testRichTextResolvedStyleUsesHTMLDivWrapperBackgroundForFooterScheme() throws {
    let html = #"""
      <meta charset='utf-8'><div style="color: #e6edf3;background-color: #0d1117;font-family: 'SF Mono','JetBrains Mono', Menlo, Monaco, 'Courier New', monospace;font-weight: normal;font-size: 13px;line-height: 20px;white-space: pre;"><div><span style="color: #ff7b72;">import</span><span style="color: #e6edf3;"> </span><span style="color: #ffa657;">AppKit</span></div><div><span style="color: #ff7b72;">import</span><span style="color: #e6edf3;"> </span><span style="color: #ffa657;">SwiftUI</span></div><br><div><span style="color: #ff7b72;">private</span><span style="color: #e6edf3;"> </span><span style="color: #ff7b72;">let</span><span style="color: #e6edf3;"> fileIconColor </span><span style="color: #ff7b72;">=</span><span style="color: #e6edf3;"> </span><span style="color: #ffa657;">Color</span><span style="color: #e6edf3;">(</span><span style="color: #d2a8ff;">red</span><span style="color: #e6edf3;">: </span><span style="color: #79c0ff;">0.75</span><span style="color: #e6edf3;">)</span></div></div>
      """#
    let resolvedAttributedString = try XCTUnwrap(
      ClipRecordRichTextAttributedStringResolver.attributedString(
        from: html,
        format: .html
      )
    )

    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: resolvedAttributedString.value,
      richText: html,
      format: .html,
      documentAttributes: resolvedAttributedString.documentAttributes
    )

    XCTAssertTrue(style.background?.affectsFooterColorScheme ?? false)
    XCTAssertFalse(style.usesAdaptiveDefaultForegroundColor)
    assertColor(style.background?.color, red: 13, green: 17, blue: 23)
  }

  func testRichTextResolvedStyleAggregatesHTMLParagraphBackgroundForFooterScheme() throws {
    let html = #"""
      <meta charset='utf-8'><p style="color: rgb(252, 252, 252); background-color: rgb(17, 17, 17);">方案 A，推荐：把缺失前景色按默认黑色处理<br>在没有显式背景时，如果<span style="background-color: oklab(0.991063 0.0000452101 0.0000197887 / 0.0470588);">.foregroundColor</span>覆盖为空，就认为这是默认黑字。</p><p style="color: rgb(252, 252, 252); background-color: rgb(17, 17, 17);">方案 B：只解析源码里的显式黑色<br>额外解析 HTML color / RTF 色表，遇到明确黑色才加浅底。</p><p style="color: rgb(252, 252, 252); background-color: rgb(17, 17, 17);">方案 C：只在展示层做对比修正<br>不改背景解析语义，渲染前按实际 dark mode 背景估算对比度。</p>
      """#
    let resolvedAttributedString = try XCTUnwrap(
      ClipRecordRichTextAttributedStringResolver.attributedString(
        from: html,
        format: .html
      )
    )

    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: resolvedAttributedString.value,
      richText: html,
      format: .html,
      documentAttributes: resolvedAttributedString.documentAttributes
    )

    XCTAssertTrue(style.background?.affectsFooterColorScheme ?? false)
    XCTAssertFalse(style.usesAdaptiveDefaultForegroundColor)
    assertColor(style.background?.color, red: 17, green: 17, blue: 17)
  }

  func testRichTextResolvedStyleUsesPageBackgroundForFooterScheme() throws {
    let html = #"<body style="background-color: rgb(20, 30, 40);">Hello Kumu</body>"#
    let resolvedAttributedString = try XCTUnwrap(
      ClipRecordRichTextAttributedStringResolver.attributedString(
        from: html,
        format: .html
      )
    )

    let style = ClipRecordRichTextBackgroundResolver.resolvedStyle(
      for: resolvedAttributedString.value,
      richText: html,
      format: .html,
      documentAttributes: resolvedAttributedString.documentAttributes
    )

    XCTAssertTrue(style.background?.affectsFooterColorScheme ?? false)
    assertColor(style.background?.color, red: 20, green: 30, blue: 40)
  }

  func testRichTextTextColorResolverDetectsStyleElementColorDeclaration() {
    let html = """
      <html>
      <head>
        <style>.s1 { color: black; }</style>
      </head>
      <body><span class="s1">Hello Kumu</span></body>
      </html>
      """

    XCTAssertTrue(
      ClipRecordRichTextTextColorResolver.hasDeclaredTextColor(in: html, format: .html)
    )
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

  private func isTimesFont(_ font: NSFont) -> Bool {
    font.familyName?.lowercased().contains("times") ?? false
  }

  private func font(in attributedString: NSAttributedString, at location: Int = 0) -> NSFont? {
    attributedString.attribute(.font, at: location, effectiveRange: nil) as? NSFont
  }
}
