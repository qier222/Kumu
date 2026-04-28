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
}
