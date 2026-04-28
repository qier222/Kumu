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

  func testFFmpegProgressOutputParsesLastPositiveTimestamp() {
    let output = Data(
      """
      frame=    1 fps=0.0 q=-1.0 size=N/A time=00:00:00.125 bitrate=N/A speed=10x
      frame=   50 fps=0.0 q=-1.0 Lsize=N/A time=00:00:02.500 bitrate=N/A speed=25x
      out_time=00:00:03.750000
      """.utf8
    )

    XCTAssertEqual(FFmpegToolRunner.duration(fromFFmpegProgressOutput: output), 3.75)
  }

  func testFFmpegProgressOutputRejectsMissingTimestamp() {
    let output = Data("Duration: N/A, start: 0.000000, bitrate: N/A".utf8)

    XCTAssertNil(FFmpegToolRunner.duration(fromFFmpegProgressOutput: output))
  }
}
