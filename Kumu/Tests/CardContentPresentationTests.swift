import AppKit
import SwiftUI
import XCTest

@testable import Kumu

final class CardPreviewLayoutTests: XCTestCase {
  func testPreviewContentHeightLeavesRoomForCardBottomView() {
    XCTAssertEqual(
      CardPreviewLayout.contentHeight,
      UISizes.CardSize.height - UISizes.CardBottomViewHeight
    )
  }

  func testRichTextCardsPreserveRichFormattingInList() {
    XCTAssertFalse(RichTextCardRenderingPolicy.rendersListCardsAsPlainText)
  }

  @MainActor
  func testRichTextCardPreservesForegroundColorsInLightAndDarkModes() throws {
    let rtf = #"""
      {\rtf1\ansi\ansicpg936\cocoartf2870
      {\fonttbl\f0\fnil\fcharset0 Menlo-Bold;\f1\fnil\fcharset0 Menlo-Regular;}
      {\colortbl;\red255\green255\blue255;\red0\green0\blue0;\red202\green51\blue35;\red57\green192\blue38;\red86\green32\blue244;}
      \f0\b\fs22 \cf2 Colors:
      \f1\b0 \
      \cf3 RED\cf2  \cf4 GREEN\cf2  \cf5 BLUE\cf2}
      """#
    let record = ClipRecord(
      type: .richText,
      sourceApp: "Terminal",
      sourceAppBundleId: "com.apple.Terminal",
      text: "Colors:\nRED GREEN BLUE",
      textCount: 22,
      richText: rtf,
      richTextFormat: .rtf
    )

    RichTextCardPayloadResolver.clearCache()

    for scheme in [ColorScheme.light, ColorScheme.dark] {
      let snapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
        clipRecord: record,
        colorScheme: scheme,
        renderRichTextCardsAsPlainText: RichTextCardRenderingPolicy.rendersListCardsAsPlainText,
        videoThumbnail: nil,
        videoMetadata: nil
      )
      let payload = try XCTUnwrap(snapshot.richTextPayload)
      let nsString = payload.attributedString.string as NSString

      let redRange = nsString.range(of: "RED")
      let greenRange = nsString.range(of: "GREEN")
      let blueRange = nsString.range(of: "BLUE")
      XCTAssertNotEqual(redRange.location, NSNotFound)
      XCTAssertNotEqual(greenRange.location, NSNotFound)
      XCTAssertNotEqual(blueRange.location, NSNotFound)

      let redColor = try XCTUnwrap(
        (payload.attributedString.attribute(.foregroundColor, at: redRange.location, effectiveRange: nil) as? NSColor)?
          .usingColorSpace(.sRGB)
      )
      let greenColor = try XCTUnwrap(
        (payload.attributedString.attribute(.foregroundColor, at: greenRange.location, effectiveRange: nil) as? NSColor)?
          .usingColorSpace(.sRGB)
      )
      let blueColor = try XCTUnwrap(
        (payload.attributedString.attribute(.foregroundColor, at: blueRange.location, effectiveRange: nil) as? NSColor)?
          .usingColorSpace(.sRGB)
      )

      XCTAssertGreaterThan(redColor.redComponent, 0.7)
      XCTAssertLessThan(redColor.greenComponent, 0.3)
      XCTAssertGreaterThan(greenColor.greenComponent, 0.7)
      XCTAssertLessThan(greenColor.redComponent, 0.3)
      XCTAssertGreaterThan(blueColor.blueComponent, 0.8)
      XCTAssertLessThan(blueColor.greenComponent, 0.3)
    }
  }
}
