import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import XCTest

@testable import Kumu

final class PerformanceOptimizationTests: XCTestCase {
  override func tearDown() {
    super.tearDown()
    ImageRenderCache.shared.clearCache()
    RichTextCardPayloadResolver.clearCache()
    FileIconProvider.clearCache()
  }

  func testImageRenderCacheDownsamples4KImageToCardBoundsAndEvictsOnPurge() throws {
    let pngData = try makeSolidPNGData(width: 3840, height: 2160)
    let fullKey = "perf-test-4k-full-\(UUID().uuidString)"
    let cardKey = "perf-test-4k-card-\(UUID().uuidString)"

    let fullImage = try XCTUnwrap(
      ImageRenderCache.shared.image(forKey: fullKey, data: pngData, maxPixelSize: nil)
    )
    let downsampledImage = try XCTUnwrap(
      ImageRenderCache.shared.image(forKey: cardKey, data: pngData, maxPixelSize: 456)
    )

    let fullCG = try XCTUnwrap(fullImage.cgImage(forProposedRect: nil, context: nil, hints: nil))
    let downsampledCG = try XCTUnwrap(
      downsampledImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
    )
    let fullBytes = ImageCacheCost.decodedBytes(for: fullCG)
    let downsampledBytes = ImageCacheCost.decodedBytes(for: downsampledCG)

    XCTAssertEqual(fullCG.width, 3840)
    XCTAssertEqual(fullCG.height, 2160)
    XCTAssertLessThanOrEqual(downsampledCG.width, 456)
    XCTAssertLessThanOrEqual(downsampledCG.height, 456)
    XCTAssertGreaterThan(fullBytes, 30 * 1024 * 1024)
    XCTAssertLessThan(downsampledBytes, 512 * 1024)
    XCTAssertGreaterThan(fullBytes / max(downsampledBytes, 1), 60)

    XCTAssertNotNil(ImageRenderCache.shared.cachedImage(forKey: cardKey))

    let expectation = expectation(description: "purge on MainActor")
    Task { @MainActor in
      MemoryCacheCoordinator.shared.purgeEphemeralCaches()
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 2)

    XCTAssertNil(ImageRenderCache.shared.cachedImage(forKey: cardKey))
  }

  func testIconProvidersRasterizeToCompactCardPixelBounds() throws {
    let appIcon = try XCTUnwrap(
      AppIconProvider.icon(forBundleId: Constants.universalClipboardBundleIdentifier)
    )
    XCTAssertLessThanOrEqual(ImageCacheCost.decodedBytes(for: appIcon), 72 * 72 * 4)

    let finderIcon = FileIconProvider.finderIcon(forPath: "/System/Applications/TextEdit.app", size: 72)
    XCTAssertLessThanOrEqual(ImageCacheCost.decodedBytes(for: finderIcon), 144 * 144 * 4)

    FileIconProvider.clearCache()
    XCTAssertNil(
      FileIconProvider.cachedFinderIcon(forPath: "/System/Applications/TextEdit.app", size: 72)
    )
  }

  @MainActor
  func testRichTextAsyncPreparationDefersMainThreadParsingUntilCached() async throws {
    let rtf = #"""
      {\rtf1\ansi\cocoartf2870
      {\fonttbl\f0\fnil\fcharset0 Menlo-Regular;}
      {\colortbl;\red255\green255\blue255;\red202\green51\blue35;\red57\green192\blue38;}
      \f0\fs22 \cf2 ERROR \cf3 OK}
      """#
    let record = ClipRecord(
      type: .richText,
      sourceApp: "Terminal",
      sourceAppBundleId: "com.apple.Terminal",
      text: "ERROR OK",
      textCount: 8,
      richText: rtf,
      richTextFormat: .rtf
    )

    MemoryCacheCoordinator.shared.purgeEphemeralCaches()

    let initialSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .dark,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    XCTAssertTrue(initialSnapshot.hasPendingAsyncResources)
    XCTAssertNil(initialSnapshot.richTextPayload)

    await AppKitClipRecordCardSnapshotCache.shared.prepareAsyncResources(for: record)

    let warmedSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .dark,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    XCTAssertFalse(warmedSnapshot.hasPendingAsyncResources)
    let payload = try XCTUnwrap(warmedSnapshot.richTextPayload)
    XCTAssertTrue(payload.attributedString.string.contains("ERROR"))
    XCTAssertTrue(payload.attributedString.string.contains("OK"))

    let errorRange = (payload.attributedString.string as NSString).range(of: "ERROR")
    let errorColor = try XCTUnwrap(
      (payload.attributedString.attribute(.foregroundColor, at: errorRange.location, effectiveRange: nil) as? NSColor)?
        .usingColorSpace(.sRGB)
    )
    XCTAssertGreaterThan(errorColor.redComponent, 0.7)
  }

  func testPasteboardMonitorAdaptivePollingBackoff() {
    XCTAssertEqual(
      PasteboardMonitor.nextPollingInterval(baseInterval: 0.5, idleSeconds: 0),
      0.5,
      accuracy: 0.001
    )
    XCTAssertEqual(
      PasteboardMonitor.nextPollingInterval(baseInterval: 0.5, idleSeconds: 29.9),
      0.5,
      accuracy: 0.001
    )
    XCTAssertEqual(
      PasteboardMonitor.nextPollingInterval(baseInterval: 0.5, idleSeconds: 30.0),
      1.0,
      accuracy: 0.001
    )
    XCTAssertEqual(
      PasteboardMonitor.nextPollingInterval(baseInterval: 0.5, idleSeconds: 600.0),
      1.0,
      accuracy: 0.001
    )
  }

  @MainActor
  func testUncachedImageCardDefersDecodeOffMainThreadAndUpdatesInPlace() async throws {
    let pngData = try makeSolidPNGData(width: 3840, height: 2160)
    let record = ClipRecord(
      type: .image,
      imageThumbnail: pngData,
      imageHeight: 2160,
      imageWidth: 3840,
      imageFormat: .png
    )

    MemoryCacheCoordinator.shared.purgeEphemeralCaches()

    let cardView = AppKitClipRecordCardNSView()
    let nonBlockingStart = ContinuousClock.now
    let pendingSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    cardView.configure(snapshot: pendingSnapshot, isSelected: false)
    let nonBlockingMs = milliseconds(since: nonBlockingStart)

    XCTAssertTrue(pendingSnapshot.hasPendingAsyncResources)
    XCTAssertLessThan(nonBlockingMs, 8.0, "Non-blocking image card config must stay under 120Hz budget")

    await AppKitClipRecordCardSnapshotCache.shared.prepareAsyncResources(
      for: record,
      allowMainThreadHTML: false
    )

    let warmedStart = ContinuousClock.now
    let warmedSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    cardView.configure(snapshot: warmedSnapshot, isSelected: false)
    let warmedMs = milliseconds(since: warmedStart)

    XCTAssertFalse(warmedSnapshot.hasPendingAsyncResources)
    XCTAssertLessThan(warmedMs, 8.0)

    // Compare against synchronous uncached decode (legacy path)
    MemoryCacheCoordinator.shared.purgeEphemeralCaches()
    let syncStart = ContinuousClock.now
    let syncSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: false
    )
    let syncMs = milliseconds(since: syncStart)
    XCTAssertFalse(syncSnapshot.hasPendingAsyncResources)
    print(
      String(
        format: "[PERF] 4K Image Card main-thread config: sync=%.2fms -> nonBlocking=%.3fms (warmed=%.3fms)",
        syncMs, nonBlockingMs, warmedMs
      )
    )
  }

  @MainActor
  func testHTMLRichTextDefersWebKitParsingDuringLiveScrollAndResolvesAfter() async throws {
    let html = """
      <html><body>
      <p style="color: rgb(220, 38, 38); font-weight: bold;">Alert Heading</p>
      <p style="color: rgb(37, 99, 235);">Formatted HTML body content for scroll test.</p>
      </body></html>
      """
    let record = ClipRecord(
      type: .richText,
      sourceApp: "Safari",
      sourceAppBundleId: "com.apple.Safari",
      text: "Alert Heading\nFormatted HTML body content for scroll test.",
      textCount: 58,
      richText: html,
      richTextFormat: .html
    )

    MemoryCacheCoordinator.shared.purgeEphemeralCaches()

    let scrollStart = ContinuousClock.now
    let scrollSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    let scrollMs = milliseconds(since: scrollStart)

    XCTAssertTrue(scrollSnapshot.hasPendingAsyncResources)
    XCTAssertNil(scrollSnapshot.richTextPayload)
    XCTAssertLessThan(scrollMs, 8.0)

    // During live scroll, HTML must stay deferred (WebKit not invoked)
    await AppKitClipRecordCardSnapshotCache.shared.prepareAsyncResources(
      for: record,
      allowMainThreadHTML: false
    )
    XCTAssertNil(RichTextCardPayloadResolver.cachedPayload(for: record))

    // Once scroll ends, HTML resolves and caches
    let resolveStart = ContinuousClock.now
    await AppKitClipRecordCardSnapshotCache.shared.prepareAsyncResources(
      for: record,
      allowMainThreadHTML: true
    )
    let resolveMs = milliseconds(since: resolveStart)

    let warmedSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    XCTAssertFalse(warmedSnapshot.hasPendingAsyncResources)
    let payload = try XCTUnwrap(warmedSnapshot.richTextPayload)
    XCTAssertTrue(payload.attributedString.string.contains("Alert Heading"))
    print(
      String(
        format: "[PERF] HTML RichText Card: scrollFrame=%.3fms (deferred WebKit=%.2fms)",
        scrollMs, resolveMs
      )
    )
  }

  @MainActor
  func testLargeTextCardTruncatesFastFor120HzScrolling() {
    let hugeText = String(repeating: "{\"key\":\"value\",\"count\":12345},", count: 8_000)
    let record = ClipRecord(type: .text, text: hugeText, textCount: hugeText.count)
    let cardView = AppKitClipRecordCardNSView()

    let start = ContinuousClock.now
    let snapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .dark,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    cardView.configure(snapshot: snapshot, isSelected: false)
    let elapsedMs = milliseconds(since: start)

    XCTAssertLessThan(elapsedMs, 8.0)
    print(String(format: "[PERF] 240KB Text Card main-thread config: %.3fms", elapsedMs))
  }

  @MainActor
  func testImageCardRendersRightSideUpWithoutFlippedLayerContents() throws {
    let pngData = try makeTopRedBottomBluePNGData(width: 456, height: 328)
    let record = ClipRecord(
      type: .image,
      imageThumbnail: pngData,
      imageHeight: 328,
      imageWidth: 456,
      imageFormat: .png
    )

    let snapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: false
    )
    let cardView = AppKitClipRecordCardNSView()
    cardView.configure(snapshot: snapshot, isSelected: false)
    cardView.layoutSubtreeIfNeeded()

    // Ensure no flipped subview assigns a CGImage directly to layer.contents (which renders upside down on macOS).
    func assertNoFlippedLayerCGImage(_ view: NSView) {
      if view.isFlipped, let layer = view.layer, layer.isGeometryFlipped,
        let contents = layer.contents,
        CFGetTypeID(contents as CFTypeRef) == CGImage.typeID
      {
        XCTFail("Flipped view \(type(of: view)) assigned CGImage directly to layer.contents")
      }
      for subview in view.subviews {
        assertNoFlippedLayerCGImage(subview)
      }
    }
    assertNoFlippedLayerCGImage(cardView)

    let rep = try XCTUnwrap(cardView.bitmapImageRepForCachingDisplay(in: cardView.bounds))
    cardView.cacheDisplay(in: cardView.bounds, to: rep)

    let scaleX = CGFloat(rep.pixelsWide) / cardView.bounds.width
    let scaleY = CGFloat(rep.pixelsHigh) / cardView.bounds.height
    let topColor = try XCTUnwrap(
      rep.colorAt(
        x: Int((10 + UISizes.CardContentWidth / 2) * scaleX),
        y: Int(30 * scaleY)
      )?.usingColorSpace(.sRGB)
    )
    let bottomColor = try XCTUnwrap(
      rep.colorAt(
        x: Int((10 + UISizes.CardContentWidth / 2) * scaleX),
        y: Int(150 * scaleY)
      )?.usingColorSpace(.sRGB)
    )

    XCTAssertGreaterThan(topColor.redComponent, 0.7, "Top half of image card should be red")
    XCTAssertLessThan(topColor.blueComponent, 0.3)
    XCTAssertGreaterThan(bottomColor.blueComponent, 0.7, "Bottom half of image card should be blue")
    XCTAssertLessThan(bottomColor.redComponent, 0.3)
  }

  @MainActor
  func testImageCardWithMissingThumbnailDoesNotMarkPendingAsync() {
    let record = ClipRecord(
      type: .image,
      imageThumbnail: nil,
      imageHeight: 100,
      imageWidth: 100,
      imageFormat: .png
    )

    let snapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: .light,
      renderRichTextCardsAsPlainText: false,
      videoThumbnail: nil,
      videoMetadata: nil,
      preferCachedResourcesOnly: true
    )
    XCTAssertFalse(snapshot.hasPendingAsyncResources)
  }

  private func milliseconds(since start: ContinuousClock.Instant) -> Double {
    let duration = ContinuousClock.now - start
    return Double(duration.components.seconds) * 1_000.0
      + Double(duration.components.attoseconds) / 1e15
  }

  private func makeSolidPNGData(width: Int, height: Int) throws -> Data {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard
      let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
      )
    else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 1)
    }
    context.setFillColor(CGColor(red: 0.2, green: 0.6, blue: 0.9, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    guard let cgImage = context.makeImage() else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 2)
    }
    let data = NSMutableData()
    guard
      let destination = CGImageDestinationCreateWithData(
        data,
        UTType.png.identifier as CFString,
        1,
        nil
      )
    else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 3)
    }
    CGImageDestinationAddImage(destination, cgImage, nil)
    guard CGImageDestinationFinalize(destination) else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 4)
    }
    return data as Data
  }

  private func makeTopRedBottomBluePNGData(width: Int, height: Int) throws -> Data {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard
      let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
      )
    else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 5)
    }
    // CGContext origin is bottom-left: y=[height/2..height] is TOP, y=[0..height/2] is BOTTOM.
    context.setFillColor(CGColor(red: 0.95, green: 0.1, blue: 0.1, alpha: 1))
    context.fill(CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))
    context.setFillColor(CGColor(red: 0.1, green: 0.2, blue: 0.95, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
    guard let cgImage = context.makeImage() else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 6)
    }
    let data = NSMutableData()
    guard
      let destination = CGImageDestinationCreateWithData(
        data,
        UTType.png.identifier as CFString,
        1,
        nil
      )
    else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 7)
    }
    CGImageDestinationAddImage(destination, cgImage, nil)
    guard CGImageDestinationFinalize(destination) else {
      throw NSError(domain: "PerformanceOptimizationTests", code: 8)
    }
    return data as Data
  }
}
