import AppKit
import XCTest

@testable import Kumu

@MainActor
final class MainWindowAppearanceTests: XCTestCase {
  func testPanelAppearanceRemovesFrameShadowAndUsesTransparentWindowCanvas() {
    let panel = NonactivatingPanel(
      contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
      styleMask: MainWindowAppearance.panelStyleMask,
      backing: .buffered,
      defer: false
    )

    MainWindowAppearance.configure(panel)

    XCTAssertFalse(panel.styleMask.contains(.titled))
    XCTAssertFalse(panel.styleMask.contains(.utilityWindow))
    XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
    XCTAssertFalse(panel.hasShadow)
    XCTAssertFalse(panel.isOpaque)
    XCTAssertEqual(panel.backgroundColor.alphaComponent, 0, accuracy: 0.001)
    XCTAssertEqual(panel.level, .statusBar)
  }

  func testBackdropViewUsesActiveBehindWindowBlurWithCssWhiteTint() throws {
    let backdropView = MainWindowBackdropAppKitView(
      frame: NSRect(x: 0, y: 0, width: 200, height: 100)
    )

    let effectView = try XCTUnwrap(
      backdropView.subviews.compactMap { $0 as? NSVisualEffectView }.first
    )
    XCTAssertEqual(effectView.material, MainWindowAppearance.backdropMaterial)
    XCTAssertEqual(effectView.blendingMode, .behindWindow)
    XCTAssertEqual(effectView.state, .active)
    XCTAssertEqual(effectView.frame, backdropView.bounds)

    let tintView = try XCTUnwrap(
      backdropView.subviews.first {
        $0.identifier == MainWindowAppearance.backdropTintViewIdentifier
      }
    )
    let tintCGColor = try XCTUnwrap(tintView.layer?.backgroundColor)
    let tintColor = try XCTUnwrap(NSColor(cgColor: tintCGColor)?.usingColorSpace(.sRGB))

    XCTAssertEqual(tintColor.redComponent, 1, accuracy: 0.001)
    XCTAssertEqual(tintColor.greenComponent, 1, accuracy: 0.001)
    XCTAssertEqual(tintColor.blueComponent, 1, accuracy: 0.001)
    XCTAssertEqual(tintColor.alphaComponent, 0.64, accuracy: 0.001)
    XCTAssertEqual(backdropView.layer?.cornerRadius ?? 0, MainWindowAppearance.cornerRadius)
    XCTAssertTrue(backdropView.layer?.masksToBounds ?? false)
    XCTAssertEqual(backdropView.layer?.borderWidth ?? 0, MainWindowAppearance.outerBorderWidth)

    let borderCGColor = try XCTUnwrap(backdropView.layer?.borderColor)
    let borderColor = try XCTUnwrap(NSColor(cgColor: borderCGColor)?.usingColorSpace(.sRGB))
    XCTAssertEqual(borderColor.redComponent, 0, accuracy: 0.001)
    XCTAssertEqual(borderColor.greenComponent, 0, accuracy: 0.001)
    XCTAssertEqual(borderColor.blueComponent, 0, accuracy: 0.001)
    XCTAssertEqual(borderColor.alphaComponent, 0.04, accuracy: 0.001)
  }

  func testBackdropViewAddsDottedGridTextureBetweenTintAndInsideBorder() throws {
    let backdropView = MainWindowBackdropAppKitView(
      frame: NSRect(x: 0, y: 0, width: 200, height: 100)
    )
    backdropView.layoutSubtreeIfNeeded()

    let tintIndex = try XCTUnwrap(
      backdropView.subviews.firstIndex {
        $0.identifier == MainWindowAppearance.backdropTintViewIdentifier
      }
    )
    let dottedGridIndex = try XCTUnwrap(
      backdropView.subviews.firstIndex {
        $0.identifier == MainWindowAppearance.dottedGridViewIdentifier
      }
    )
    let insideBorderIndex = try XCTUnwrap(
      backdropView.subviews.firstIndex {
        $0.identifier == MainWindowAppearance.insideBorderViewIdentifier
      }
    )
    let dottedGridView = try XCTUnwrap(
      backdropView.subviews[dottedGridIndex] as? MainWindowDottedGridView
    )

    XCTAssertEqual(dottedGridView.frame, backdropView.bounds)
    XCTAssertEqual(dottedGridView.spacing, MainWindowAppearance.dottedGridSpacing)
    XCTAssertEqual(dottedGridView.dotDiameter, MainWindowAppearance.dottedGridDotDiameter)
    XCTAssertEqual(dottedGridView.alphaValue, MainWindowAppearance.dottedGridOpacity)
    XCTAssertLessThan(tintIndex, dottedGridIndex)
    XCTAssertLessThan(dottedGridIndex, insideBorderIndex)
    XCTAssertNil(dottedGridView.hitTest(NSPoint(x: 10, y: 10)))
  }

  func testDottedGridUsesUniformEdgeInsets() {
    let gridView = MainWindowDottedGridView(
      frame: NSRect(x: 0, y: 0, width: 200, height: 100)
    )

    let centers = gridView.dotCenters(in: gridView.bounds)
    let radius = gridView.dotDiameter / 2
    let minX = centers.map(\.x).min() ?? 0
    let maxX = centers.map(\.x).max() ?? 0
    let minY = centers.map(\.y).min() ?? 0
    let maxY = centers.map(\.y).max() ?? 0

    XCTAssertEqual(
      minX - radius,
      MainWindowAppearance.dottedGridEdgeInset,
      accuracy: 0.001
    )
    XCTAssertEqual(
      gridView.bounds.maxX - maxX - radius,
      MainWindowAppearance.dottedGridEdgeInset,
      accuracy: 0.001
    )
    XCTAssertEqual(
      minY - radius,
      MainWindowAppearance.dottedGridEdgeInset,
      accuracy: 0.001
    )
    XCTAssertEqual(
      gridView.bounds.maxY - maxY - radius,
      MainWindowAppearance.dottedGridEdgeInset,
      accuracy: 0.001
    )
  }

  func testDottedGridOmitsCornerDots() {
    let gridView = MainWindowDottedGridView(
      frame: NSRect(x: 0, y: 0, width: 200, height: 100)
    )

    let centers = gridView.dotCenters(in: gridView.bounds)
    let radius = gridView.dotDiameter / 2
    let left = gridView.bounds.minX + MainWindowAppearance.dottedGridEdgeInset + radius
    let right = gridView.bounds.maxX - MainWindowAppearance.dottedGridEdgeInset - radius
    let top = gridView.bounds.minY + MainWindowAppearance.dottedGridEdgeInset + radius
    let bottom = gridView.bounds.maxY - MainWindowAppearance.dottedGridEdgeInset - radius
    let cornerCenters = [
      NSPoint(x: left, y: top),
      NSPoint(x: right, y: top),
      NSPoint(x: left, y: bottom),
      NSPoint(x: right, y: bottom),
    ]

    for cornerCenter in cornerCenters {
      XCTAssertFalse(
        centers.contains { center in
          abs(center.x - cornerCenter.x) < 0.001 && abs(center.y - cornerCenter.y) < 0.001
        }
      )
    }
  }

  func testBackdropViewKeepsWhiteInsideBorderInsetFromOuterBorder() throws {
    let backdropView = MainWindowBackdropAppKitView(
      frame: NSRect(x: 0, y: 0, width: 200, height: 100)
    )
    backdropView.layoutSubtreeIfNeeded()

    let insideBorderView = try XCTUnwrap(
      backdropView.subviews.first {
        $0.identifier == MainWindowAppearance.insideBorderViewIdentifier
      }
    )

    XCTAssertEqual(
      insideBorderView.frame,
      backdropView.bounds.insetBy(
        dx: MainWindowAppearance.outerBorderWidth,
        dy: MainWindowAppearance.outerBorderWidth
      )
    )
    XCTAssertEqual(
      insideBorderView.layer?.cornerRadius ?? 0,
      MainWindowAppearance.cornerRadius - MainWindowAppearance.outerBorderWidth
    )
    XCTAssertEqual(insideBorderView.layer?.borderWidth ?? 0, MainWindowAppearance.insideBorderWidth)

    let borderCGColor = try XCTUnwrap(insideBorderView.layer?.borderColor)
    let borderColor = try XCTUnwrap(NSColor(cgColor: borderCGColor)?.usingColorSpace(.sRGB))
    XCTAssertEqual(borderColor.redComponent, 1, accuracy: 0.001)
    XCTAssertEqual(borderColor.greenComponent, 1, accuracy: 0.001)
    XCTAssertEqual(borderColor.blueComponent, 1, accuracy: 0.001)
    XCTAssertEqual(borderColor.alphaComponent, 0.16, accuracy: 0.001)
  }
}
