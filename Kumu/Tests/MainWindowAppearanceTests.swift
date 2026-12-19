import AppKit
import SwiftUI
import XCTest

@testable import Kumu

@MainActor
final class MainWindowAppearanceTests: XCTestCase {
  func testPanelAppearanceRestoresPreDottedUtilityPanelShadowAndTransparentCanvas() {
    let panel = NonactivatingPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
      styleMask: MainWindowAppearance.panelStyleMask,
      backing: .buffered,
      defer: false
    )

    MainWindowAppearance.configure(panel)

    XCTAssertTrue(MainWindowAppearance.panelStyleMask.contains(.utilityWindow))
    XCTAssertFalse(panel.styleMask.contains(.titled))
    XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
    XCTAssertTrue(panel.hasShadow)
    XCTAssertFalse(panel.isOpaque)
    XCTAssertEqual(panel.backgroundColor.alphaComponent, 0, accuracy: 0.001)
    XCTAssertTrue(panel.isFloatingPanel)
    XCTAssertFalse(panel.hidesOnDeactivate)
    XCTAssertEqual(panel.level, CrossApplicationOverlayPanelPolicy.panelLevel)
    XCTAssertEqual(panel.level, .statusBar)
    XCTAssertLessThan(
      panel.level.rawValue,
      Int(CGWindowLevelForKey(.draggingWindow)),
      "Panel level must stay below kCGDraggingWindowLevel so CoreDrag drag images and drop targets work"
    )
  }

  func testPanelCanJoinOtherApplicationsFullscreenSpaces() {
    let panel = NonactivatingPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
      styleMask: MainWindowAppearance.panelStyleMask,
      backing: .buffered,
      defer: false
    )

    MainWindowAppearance.configure(panel)

    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllApplications))
    XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces))
    XCTAssertTrue(panel.collectionBehavior.contains(.stationary))
    XCTAssertTrue(panel.collectionBehavior.contains(.fullScreenAuxiliary))
  }

  func testPanelShowsAcrossApplicationsBeforeTakingKeyFocus() {
    let panel = PresentationRecordingPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
      styleMask: MainWindowAppearance.panelStyleMask,
      backing: .buffered,
      defer: false
    )

    panel.showOverActiveApplication()

    XCTAssertEqual(panel.presentationEvents, [.orderFrontRegardless, .makeKey])
  }

  func testBackdropMaterialUsesMenuBehindWindowWithoutCustomTintOrBorders() {
    XCTAssertEqual(MainWindowAppearance.cornerRadius, 26)
    XCTAssertEqual(MainWindowAppearance.backdropMaterial, .menu)
    XCTAssertEqual(MainWindowAppearance.backdropBlendingMode, .behindWindow)
  }

  func testAppKitCardUsesPreDottedLightAndDarkBackgroundsWithoutDropShadow() throws {
    let record = ClipRecord(type: .text, text: "Hello Kumu")

    let lightCard = AppKitClipRecordCardNSView()
    let lightSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: true,
      videoThumbnail: nil,
      videoMetadata: nil
    )
    lightCard.configure(snapshot: lightSnapshot, isSelected: false)

    let lightLayer = try XCTUnwrap(lightCard.layer)
    let lightBackground = try XCTUnwrap(
      lightLayer.backgroundColor.flatMap { NSColor(cgColor: $0) }?.usingColorSpace(.sRGB)
    )
    assertColor(lightBackground, matches: NSColor.white.withAlphaComponent(0.75))
    XCTAssertTrue(lightLayer.masksToBounds)
    XCTAssertEqual(lightLayer.shadowOpacity, 0)
    XCTAssertEqual(lightLayer.shadowRadius, 0)
    XCTAssertNil(lightLayer.shadowPath)

    let darkCard = AppKitClipRecordCardNSView()
    let darkSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .dark,
      renderRichTextCardsAsPlainText: true,
      videoThumbnail: nil,
      videoMetadata: nil
    )
    darkCard.configure(snapshot: darkSnapshot, isSelected: false)

    let darkLayer = try XCTUnwrap(darkCard.layer)
    let darkBackground = try XCTUnwrap(
      darkLayer.backgroundColor.flatMap { NSColor(cgColor: $0) }?.usingColorSpace(.sRGB)
    )
    assertColor(darkBackground, matches: NSColor.black.withAlphaComponent(0.3))
    XCTAssertTrue(darkLayer.masksToBounds)
    XCTAssertEqual(darkLayer.shadowOpacity, 0)
    XCTAssertEqual(darkLayer.shadowRadius, 0)
    XCTAssertNil(darkLayer.shadowPath)
  }

  private func assertColor(
    _ color: NSColor,
    matches expectedColor: NSColor,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let actual = color.usingColorSpace(.sRGB)
    let expected = expectedColor.usingColorSpace(.sRGB)

    XCTAssertEqual(
      actual?.redComponent ?? -1,
      expected?.redComponent ?? -2,
      accuracy: 0.001,
      file: file,
      line: line
    )
    XCTAssertEqual(
      actual?.greenComponent ?? -1,
      expected?.greenComponent ?? -2,
      accuracy: 0.001,
      file: file,
      line: line
    )
    XCTAssertEqual(
      actual?.blueComponent ?? -1,
      expected?.blueComponent ?? -2,
      accuracy: 0.001,
      file: file,
      line: line
    )
    XCTAssertEqual(
      actual?.alphaComponent ?? -1,
      expected?.alphaComponent ?? -2,
      accuracy: 0.001,
      file: file,
      line: line
    )
  }
}

private final class PresentationRecordingPanel: NonactivatingPanel {
  enum Event: Equatable {
    case orderFrontRegardless
    case makeKey
  }

  private(set) var presentationEvents: [Event] = []

  override func orderFrontRegardless() {
    presentationEvents.append(.orderFrontRegardless)
  }

  override func makeKey() {
    presentationEvents.append(.makeKey)
  }
}
