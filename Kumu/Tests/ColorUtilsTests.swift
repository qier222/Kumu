import AppKit
import SwiftUI
import XCTest

@testable import Kumu

final class ColorUtilsTests: XCTestCase {
  // MARK: - Helpers

  private func extractSRGB(_ color: Color) -> RGBA? {
    let nsColor = NSColor(color)
    guard let sRGBColor = nsColor.usingColorSpace(.sRGB) else { return nil }
    return RGBA(
      red: sRGBColor.redComponent,
      green: sRGBColor.greenComponent,
      blue: sRGBColor.blueComponent,
      alpha: sRGBColor.alphaComponent
    )
  }

  private func assertColor(
    _ color: Color?,
    equals expected: Color,
    accuracy: Double = 0.01,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    guard let color = color else {
      XCTFail("color is nil", file: file, line: line)
      return
    }
    guard let lhs = extractSRGB(color), let rhs = extractSRGB(expected) else {
      XCTFail("failed to extract sRGB components", file: file, line: line)
      return
    }
    XCTAssertEqual(Double(lhs.red), Double(rhs.red), accuracy: accuracy, file: file, line: line)
    XCTAssertEqual(
      Double(lhs.green), Double(rhs.green), accuracy: accuracy, file: file, line: line)
    XCTAssertEqual(Double(lhs.blue), Double(rhs.blue), accuracy: accuracy, file: file, line: line)
    XCTAssertEqual(
      Double(lhs.alpha), Double(rhs.alpha), accuracy: accuracy, file: file, line: line)
  }

  // MARK: - hexStringToColor

  func test_hexStringToColor_supportsVariousLengths() {
    // #RRGGBB
    assertColor(
      ColorUtils.hexStringToColor("#FF0000"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )

    // #01A03D -> RGB(1, 160, 61)
    assertColor(
      ColorUtils.hexStringToColor("#01A03D"),
      equals: Color(red: 1.0 / 255.0, green: 160.0 / 255.0, blue: 61.0 / 255.0, opacity: 1)
    )

    // RRGGBB without # is not supported
    XCTAssertNil(ColorUtils.hexStringToColor("00FF00"))

    // #RGB -> #RRGGBB
    let abc = ColorUtils.hexStringToColor("#abc")
    XCTAssertNotNil(abc)
    if let comps = extractSRGB(abc!) {
      XCTAssertEqual(Double(comps.red), 0xAA as Double / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.green), 0xBB as Double / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.blue), 0xCC as Double / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.alpha), 1.0, accuracy: 0.0001)
    }

    // #RGBA -> #RRGGBBAA
    let rgba4 = ColorUtils.hexStringToColor("#0f08")
    XCTAssertNotNil(rgba4)
    if let comps = extractSRGB(rgba4!) {
      XCTAssertEqual(Double(comps.red), 0x00 as Double / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.green), 0xFF as Double / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.blue), 0x00 as Double / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.alpha), 0x88 as Double / 255.0, accuracy: 0.01)
    }
  }

  func test_hexStringToColor_rejectsInvalid() {
    XCTAssertNil(ColorUtils.hexStringToColor("#12"))
    XCTAssertNil(ColorUtils.hexStringToColor("#12345"))
    XCTAssertNil(ColorUtils.hexStringToColor("gggggg"))
  }

  // MARK: - rgbStringToColor

  func test_rgbStringToColor_parsesDecimalAndPercent() {
    assertColor(
      ColorUtils.rgbStringToColor("rgb(255, 0, 0)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.rgbStringToColor("rgba(255,0,0,0.5)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 0.5)
    )
    assertColor(
      ColorUtils.rgbStringToColor("rgb(100%, 50%, 0%)"),
      equals: Color(red: 1, green: 0.5, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.rgbStringToColor("rgb(255 0 0 / 0.5)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 0.5)
    )
    assertColor(
      ColorUtils.rgbStringToColor("rgba(255,0,0,50%)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 0.5)
    )
  }

  func test_rgbStringToColor_supportsARGB() {
    assertColor(
      ColorUtils.rgbStringToColor("argb(0.25, 255, 0, 0)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 0.25)
    )
    assertColor(
      ColorUtils.rgbStringToColor("argb(50% 100% 0% 0%)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 0.5)
    )
  }

  // MARK: - ClipRecordActionResolver

  func test_clipRecordActionResolver_createsRGBAActionForHexColor() {
    let record = ClipRecord(type: .color, text: "#FF0000", color: "#FF0000", colorFormat: .hex)

    let action = ClipRecordActionResolver.actions(for: record)
      .first { $0.id == "color.rgba" }

    XCTAssertEqual(action?.output, "rgba(255, 0, 0, 1)")
    XCTAssertEqual(action?.outputType, .color)
    XCTAssertEqual(action?.colorFormat, .rgb)
  }

  func test_clipRecordActionResolver_createsTextActionsForTextRecord() {
    let record = ClipRecord(type: .text, text: "Hello Kumu")

    let actions = ClipRecordActionResolver.actions(for: record)

    XCTAssertEqual(actions.first { $0.id == "text.uppercase" }?.output, "HELLO KUMU")
    XCTAssertEqual(actions.first { $0.id == "text.lowercase" }?.output, "hello kumu")
    XCTAssertEqual(actions.first { $0.id == "text.base64_encode" }?.output, "SGVsbG8gS3VtdQ==")
    XCTAssertNotNil(actions.first { $0.id == "text.base64_decode" })
    XCTAssertEqual(actions.first { $0.id == "text.uppercase" }?.outputType, .text)
  }

  func test_clipRecordActionResolver_keepsNoopTextActions() {
    let record = ClipRecord(type: .text, text: "HELLO")

    let actions = ClipRecordActionResolver.actions(for: record)

    XCTAssertEqual(actions.first { $0.id == "text.uppercase" }?.output, "HELLO")
  }

  func test_clipRecordActionResolver_marksInvalidTextActions() {
    let record = ClipRecord(type: .text, text: "Hello Kumu")

    let action = ClipRecordActionResolver.actions(for: record)
      .first { $0.id == "text.base64_decode" }

    XCTAssertEqual(action?.isOutputValid, false)
    XCTAssertEqual(action?.output, "")
    XCTAssertEqual(action?.outputError, "Invalid Base64 text")
  }

  func test_clipRecordActionResolver_createsCaseStyleTextActions() {
    let record = ClipRecord(type: .text, text: "hello Kumu-example_text")

    let actions = ClipRecordActionResolver.actions(for: record)

    XCTAssertEqual(actions.first { $0.id == "text.sentence_case" }?.output, "Hello kumu-example_text")
    XCTAssertEqual(actions.first { $0.id == "text.camel_case" }?.output, "helloKumuExampleText")
    XCTAssertEqual(actions.first { $0.id == "text.pascal_case" }?.output, "HelloKumuExampleText")
    XCTAssertEqual(actions.first { $0.id == "text.snake_case" }?.output, "hello_kumu_example_text")
    XCTAssertEqual(actions.first { $0.id == "text.kebab_case" }?.output, "hello-kumu-example-text")
    XCTAssertEqual(actions.first { $0.id == "text.constant_case" }?.output, "HELLO_KUMU_EXAMPLE_TEXT")
  }

  func test_clipRecordActionResolver_decodesTextActionsWhenValid() {
    let record = ClipRecord(type: .text, text: "SGVsbG8gS3VtdQ==")

    let action = ClipRecordActionResolver.actions(for: record)
      .first { $0.id == "text.base64_decode" }

    XCTAssertEqual(action?.isOutputValid, true)
    XCTAssertEqual(action?.output, "Hello Kumu")
  }

  func test_clipRecordActionResolver_filtersTextActions() {
    let record = ClipRecord(type: .text, text: "Hello Kumu")

    let actions = ClipRecordActionResolver.filteredActions(for: record, query: "base64")

    XCTAssertEqual(actions.first?.id, "text.base64_encode")
  }

  func test_clipRecordActionResolver_encodesURLComponentText() {
    let record = ClipRecord(type: .text, text: "name=Kumu & mode=debug")

    let action = ClipRecordActionResolver.actions(for: record)
      .first { $0.id == "text.url_encode" }

    XCTAssertEqual(action?.output, "name%3DKumu%20%26%20mode%3Ddebug")
  }

  func test_clipRecordActionResolver_filtersColorActions() {
    let record = ClipRecord(type: .color, text: "#336699", color: "#336699", colorFormat: .hex)

    let actions = ClipRecordActionResolver.filteredActions(for: record, query: "rgba color")

    XCTAssertEqual(actions.first?.id, "color.rgba")
  }

  func test_clipRecordActionResolver_prefersExactRGBAction() {
    let record = ClipRecord(type: .color, text: "#336699", color: "#336699", colorFormat: .hex)

    let actions = ClipRecordActionResolver.filteredActions(for: record, query: "rgb")

    XCTAssertEqual(actions.first?.id, "color.rgb")
    XCTAssertEqual(actions.first?.colorFormat, .rgb)
  }

  func test_clipRecordActionResolver_assignsTargetColorFormat() {
    let record = ClipRecord(type: .color, text: "#336699", color: "#336699", colorFormat: .hex)

    let hslAction = ClipRecordActionResolver.actions(for: record)
      .first { $0.id == "color.hsl" }

    XCTAssertEqual(hslAction?.colorFormat, .hsl)
  }

  // MARK: - appleColorStringToColor

  func test_appleColorStringToColor_supportsWhiteRGBHSBAndPositional() {
    // white + alpha
    assertColor(
      ColorUtils.appleColorStringToColor("UIColor(white: 0.7, alpha: 1.0)"),
      equals: Color(red: 0.7, green: 0.7, blue: 0.7, opacity: 1.0)
    )

    // RGB with fractions
    let nsRgb = ColorUtils.appleColorStringToColor(
      "NSColor(red: 128/255, green: 51/255, blue: 204/255, alpha: 1.0)"
    )
    XCTAssertNotNil(nsRgb)
    if let comps = extractSRGB(nsRgb!) {
      XCTAssertEqual(Double(comps.red), 128.0 / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.green), 51.0 / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.blue), 204.0 / 255.0, accuracy: 0.01)
      XCTAssertEqual(Double(comps.alpha), 1.0, accuracy: 0.0001)
    }

    // HSB with degrees/percent and opacity label
    let hsb = ColorUtils.appleColorStringToColor(
      "Color(hue: 240, saturation: 100, brightness: 50, opacity: 50)"
    )
    XCTAssertNotNil(hsb)
    let expectedHSB = Color(
      hue: 240.0 / 360.0,
      saturation: 1.0,
      brightness: 0.5,
      opacity: 0.5
    )
    assertColor(hsb, equals: expectedHSB)

    // Positional RGBA
    assertColor(
      ColorUtils.appleColorStringToColor("UIColor(0.5, 0.2, 0.8, 1.0)"),
      equals: Color(red: 0.5, green: 0.2, blue: 0.8, opacity: 1.0)
    )

    // Invalid
    XCTAssertNil(ColorUtils.appleColorStringToColor("UIColor(unknown: 1)"))
  }

  // MARK: - cmykStringToColor

  func test_cmykStringToColor_basicAndPercent() {
    assertColor(
      ColorUtils.cmykStringToColor("cmyk(0, 100, 100, 0)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.cmykStringToColor("cmyk(0% 0% 0% 0% / 50%)"),
      equals: Color(red: 1, green: 1, blue: 1, opacity: 0.5)
    )
  }

  // MARK: - hwbStringToColor

  func test_hwbStringToColor_commonCases() {
    assertColor(
      ColorUtils.hwbStringToColor("hwb(0 0% 0%)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.hwbStringToColor("hwb(240 0% 0%)"),
      equals: Color(red: 0, green: 0, blue: 1, opacity: 1)
    )
    assertColor(
      ColorUtils.hwbStringToColor("hwb(120 100% 0% / 0.25)"),
      equals: Color(red: 1, green: 1, blue: 1, opacity: 0.25)
    )
  }

  // MARK: - labStringToColor

  func test_labStringToColor_extremes() {
    assertColor(
      ColorUtils.labStringToColor("lab(0% 0 0)"),
      equals: Color(red: 0, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.labStringToColor("lab(100% 0 0)"),
      equals: Color(red: 1, green: 1, blue: 1, opacity: 1)
    )
  }

  // MARK: - lchStringToColor

  func test_lchStringToColor_extremes() {
    assertColor(
      ColorUtils.lchStringToColor("lch(0% 0 0)"),
      equals: Color(red: 0, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.lchStringToColor("lch(100% 0 0)"),
      equals: Color(red: 1, green: 1, blue: 1, opacity: 1)
    )
  }

  // MARK: - oklabStringToColor

  func test_oklabStringToColor_extremes() {
    assertColor(
      ColorUtils.oklabStringToColor("oklab(0% 0 0)"),
      equals: Color(red: 0, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.oklabStringToColor("oklab(100% 0 0)"),
      equals: Color(red: 1, green: 1, blue: 1, opacity: 1)
    )
  }

  // MARK: - oklchStringToColor

  func test_oklchStringToColor_extremes() {
    assertColor(
      ColorUtils.oklchStringToColor("oklch(0% 0 0)"),
      equals: Color(red: 0, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.oklchStringToColor("oklch(100% 0 0)"),
      equals: Color(red: 1, green: 1, blue: 1, opacity: 1)
    )
  }

  // MARK: - hslStringToColor

  func test_hslStringToColor_parsesCommonForms() {
    // Basic hsl
    assertColor(
      ColorUtils.hslStringToColor("hsl(0, 100%, 50%)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )
    // hsla with alpha as decimal -> pure green with alpha 0.25
    assertColor(
      ColorUtils.hslStringToColor("hsla(120, 100%, 50%, 0.25)"),
      equals: Color(red: 0, green: 1, blue: 0, opacity: 0.25)
    )
    // Degrees beyond 360
    let hsl480 = ColorUtils.hslStringToColor("hsl(480deg, 50%, 50%)")
    // 480deg = 120deg (green); with 50% saturation and 50% lightness -> RGB = (0.25, 0.75, 0.25)
    let expected480 = Color(red: 0.25, green: 0.75, blue: 0.25, opacity: 1.0)
    assertColor(hsl480, equals: expected480)
    // Slash alpha percent
    assertColor(
      ColorUtils.hslStringToColor("hsl(0 0% 0% / 30%)"),
      equals: Color(red: 0, green: 0, blue: 0, opacity: 0.3)
    )
  }

  // MARK: - stringToColor aggregator

  func test_stringToColor_coversAllParsersAndInvalid() {
    assertColor(
      ColorUtils.stringToColor("  #112233  "),
      equals: ColorUtils.hexStringToColor("#112233")!
    )
    assertColor(
      ColorUtils.stringToColor("rgb(255, 0, 0)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.stringToColor("UIColor(red: 1, green: 0, blue: 0, alpha: 1)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.stringToColor("hsl(0, 100%, 50%)"),
      equals: Color(red: 1, green: 0, blue: 0, opacity: 1)
    )
    assertColor(
      ColorUtils.stringToColor("hwb(240 0% 0%)"),
      equals: Color(red: 0, green: 0, blue: 1, opacity: 1)
    )
    XCTAssertNil(ColorUtils.stringToColor("not a color"))
  }

  // MARK: - formatColorString

  func test_formatColorString_supportsAllColorFormats() {
    let sourceColor = NSColor(srgbRed: 0.18, green: 0.42, blue: 0.73, alpha: 1)

    for format in ColorFormat.allCases {
      let formatted = ColorUtils.formatColorString(from: sourceColor, format: format)
      XCTAssertNotNil(formatted, "missing formatter for \(format.rawValue)")
      XCTAssertNotNil(formatted?.toColor(), "formatted string is not parseable for \(format.rawValue)")
    }
  }

  func test_getColorFormat_recognizesHWB() {
    XCTAssertEqual(ColorUtils.getColorFormat("hwb(240 0% 0%)"), "HWB")
  }

  // MARK: - Color extension

  func test_toRGBAString_formatsCorrectly() {
    let red = Color(red: 1, green: 0, blue: 0, opacity: 1)
    XCTAssertEqual(red.toRGBAString(), "rgba(255, 0, 0, 1.0)")

    let custom = Color(red: 10.0 / 255.0, green: 20.0 / 255.0, blue: 30.0 / 255.0, opacity: 0.5)
    let actual = custom.toRGBAString()
    XCTAssertTrue(["rgba(10, 20, 29, 0.5)", "rgba(10, 20, 30, 0.5)"].contains(actual))
  }
}
