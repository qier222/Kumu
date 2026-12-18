import CoreGraphics
import ImageIO
import XCTest

@testable import Kumu

final class VideoThumbnailGeneratorTests: XCTestCase {

  func testAVFoundationSupportedVideoExtensionsSupportThumbnailGeneration() {
    let supportedExtensions = [
      "mov", "qt",
      "mp4", "m4v",
      "mpeg", "mpg", "mpe", "m1v", "mpv",
      "m2v", "mpv2",
      "ts", "mts", "m2t", "m2ts",
      "avi",
      "dv", "dif",
      "3gp", "3gpp", "sdv",
      "3g2", "3gp2",
      "m3u", "m3u8",
      "aivu",
    ]

    for ext in supportedExtensions {
      let url = URL(fileURLWithPath: "/tmp/example.\(ext)")
      XCTAssertTrue(VideoThumbnailGenerator.canGenerateThumbnail(for: url))
    }
  }

  func testUnsupportedVideoExtensionsAreIgnoredForThumbnailGeneration() {
    let urls = [
      URL(fileURLWithPath: "/tmp/example.exe"),
      URL(fileURLWithPath: "/tmp/example.zip"),
    ]

    for url in urls {
      XCTAssertFalse(VideoThumbnailGenerator.canGenerateThumbnail(for: url))
    }
  }

  func testQuickLookFallbackVideoExtensionsSupportThumbnailGeneration() {
    let urls = [
      URL(fileURLWithPath: "/tmp/example.webm"),
      URL(fileURLWithPath: "/tmp/example.mkv"),
      URL(fileURLWithPath: "/tmp/example.ogv"),
    ]

    for url in urls {
      XCTAssertTrue(VideoThumbnailGenerator.canGenerateThumbnail(for: url))
    }
  }

  func testNonVideoExtensionIsIgnored() {
    let urls = [
      URL(fileURLWithPath: "/tmp/example.txt"),
      URL(fileURLWithPath: "/tmp/example.mp3"),
      URL(fileURLWithPath: "/tmp/example.m4a"),
    ]

    for url in urls {
      XCTAssertFalse(VideoThumbnailGenerator.canGenerateThumbnail(for: url))
    }
  }

  func testFFmpegDurationOutputParsesPositiveFiniteSeconds() {
    let output = Data(
      """
      Input #0, matroska,webm, from '/tmp/example.webm':
        Duration: 01:02:03.456, start: 0.000000, bitrate: 6 kb/s
      """.utf8
    )

    XCTAssertEqual(FFmpegToolRunner.duration(fromFFmpegOutput: output), 3723.456)
  }

  func testFFmpegDurationOutputRejectsInvalidSeconds() {
    let outputs = [
      Data("Duration: N/A, start: 0.000000, bitrate: N/A".utf8),
      Data("Duration: 00:00:00.000, start: 0.000000, bitrate: N/A".utf8),
      Data("no duration here".utf8),
    ]

    for output in outputs {
      XCTAssertNil(FFmpegToolRunner.duration(fromFFmpegOutput: output))
    }
  }

  func testFFmpegMetadataOutputParsesVideoStreamFields() {
    let output = Data(
      """
      Input #0, matroska,webm, from '/tmp/example.mkv':
        Duration: 00:01:02.400, start: 0.000000, bitrate: 6000 kb/s
        Stream #0:0: Video: h264 (High), yuv420p(progressive), 1920x1080, 23.976 fps
      """.utf8
    )

    let metadata = FFmpegToolRunner.metadata(fromFFmpegOutput: output)
    XCTAssertEqual(metadata?.duration, 62.4)
    XCTAssertEqual(metadata?.dimensions, "1920x1080")
    XCTAssertEqual(metadata?.frameRate, "23.98 fps")
    XCTAssertEqual(metadata?.codec, "H.264")
  }

  func testVideoFileMetadataRoundTripsSingleFieldEncoding() {
    let metadata = VideoFileMetadata(
      format: "MKV",
      duration: 3723.456,
      dimensions: "1920x1080",
      frameRate: "24 fps",
      codec: "H.264",
      isPlayable: false
    )

    XCTAssertEqual(VideoFileMetadata(encoded: metadata.encoded), metadata)
  }

  func testVideoFileMetadataRejectsUnexpectedFieldCount() {
    XCTAssertNil(VideoFileMetadata(encoded: "3723.456"))
  }

  func testVideoThumbnailCacheUsesStoredThumbnailWhenModelHasNotRefreshed() {
    let fileID = UUID()
    let cachedThumbnail = Data([1, 2, 3])
    let file = FileRecord(id: fileID, path: "/tmp/example.webm")

    VideoThumbnailCache.storeThumbnail(cachedThumbnail, for: fileID)

    XCTAssertEqual(VideoThumbnailCache.thumbnail(for: file), cachedThumbnail)
  }

  func testVideoThumbnailCachePrefersPersistedThumbnail() {
    let fileID = UUID()
    let cachedThumbnail = Data([1, 2, 3])
    let persistedThumbnail = Data([4, 5, 6])
    let file = FileRecord(
      id: fileID,
      path: "/tmp/example.webm",
      videoThumbnail: persistedThumbnail
    )

    VideoThumbnailCache.storeThumbnail(cachedThumbnail, for: fileID)

    XCTAssertEqual(VideoThumbnailCache.thumbnail(for: file), persistedThumbnail)
  }

  func testVideoMetadataCachePrefersPersistedMetadata() {
    let fileID = UUID()
    let cachedMetadata = VideoFileMetadata(format: "Cached")
    let persistedMetadata = VideoFileMetadata(format: "Persisted")
    let file = FileRecord(
      id: fileID,
      path: "/tmp/example.webm",
      videoMetadata: persistedMetadata.encoded
    )

    VideoFileMetadataCache.storeEncodedMetadata(cachedMetadata.encoded, for: fileID)

    XCTAssertEqual(VideoFileMetadataCache.metadata(for: file), persistedMetadata)
  }

  func testVideoThumbnailUpdatedNotificationStoresThumbnailInCache() {
    let fileID = UUID()
    let notificationThumbnail = Data([7, 8, 9])
    let message = Notifications.VideoThumbnailUpdated(
      recordID: UUID(),
      fileID: fileID,
      thumbnail: notificationThumbnail,
      videoMetadata: nil
    )

    _ = Notifications.VideoThumbnailUpdated.makeNotification(message, object: nil)

    let file = FileRecord(id: fileID, path: "/tmp/example.webm")
    XCTAssertEqual(VideoThumbnailCache.thumbnail(for: file), notificationThumbnail)
  }

  func testVideoCoverDataCropsToCardCoverAspectRatio() throws {
    let image = try makeTestImage(width: 456, height: 900)

    let data = try XCTUnwrap(ThumbnailDataFactory.videoCoverData(from: image))
    let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
    let thumbnail = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))

    XCTAssertEqual(
      CGFloat(thumbnail.width) / CGFloat(thumbnail.height),
      ThumbnailDataFactory.videoCoverMaximumSize.width
        / ThumbnailDataFactory.videoCoverMaximumSize.height,
      accuracy: 0.01
    )
  }

  func testFFmpegToolRunnerTerminatesHangingProcessAfterTimeout() {
    let output = FFmpegToolRunner.run(
      executableURL: URL(fileURLWithPath: "/bin/sleep"),
      arguments: ["5"],
      timeout: 0.2
    )

    XCTAssertTrue(output.timedOut)
    XCTAssertEqual(output.exitStatus, -1)
  }
}

private func makeTestImage(width: Int, height: Int) throws -> CGImage {
  let colorSpace = CGColorSpaceCreateDeviceRGB()
  guard
    let context = CGContext(
      data: nil,
      width: width,
      height: height,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: colorSpace,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
  else {
    throw NSError(domain: "KumuTests", code: 1)
  }

  context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1))
  context.fill(CGRect(x: 0, y: 0, width: width, height: height))

  guard let image = context.makeImage() else {
    throw NSError(domain: "KumuTests", code: 2)
  }

  return image
}
