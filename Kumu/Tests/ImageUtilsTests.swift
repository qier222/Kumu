import AppKit
import XCTest

@testable import Kumu

final class ImageUtilsTests: XCTestCase {
  func testHEICAndHEIFExtensionsAreRecognizedAsImages() {
    XCTAssertTrue(ImageUtils.isImageFileExtension("heic"))
    XCTAssertTrue(ImageUtils.isImageFileExtension("heif"))
  }

  func testImageExtensionRecognitionIsCaseAndDotInsensitive() {
    XCTAssertTrue(ImageUtils.isImageFileExtension(".HEIC"))
    XCTAssertTrue(ImageUtils.isImageFileExtension("TIF"))
  }

  func testNonImageExtensionIsIgnored() {
    XCTAssertFalse(ImageUtils.isImageFileExtension("txt"))
  }

  func testResizedHandlesZeroSizedImageWithoutCrashOrNaN() {
    let emptyImage = NSImage(size: .zero)

    let resizedByMax = ImageUtils.resized(image: emptyImage, target: .maxSize(CGSize(width: 100, height: 100)))
    let resizedByWidth = ImageUtils.resized(image: emptyImage, target: .width(100))
    let resizedByHeight = ImageUtils.resized(image: emptyImage, target: .height(100))

    XCTAssertEqual(resizedByMax.size, .zero)
    XCTAssertEqual(resizedByWidth.size, .zero)
    XCTAssertEqual(resizedByHeight.size, .zero)
  }

  func testResizedRejectsNonPositiveTargetDimensions() {
    let image = NSImage(size: NSSize(width: 200, height: 100))

    XCTAssertEqual(ImageUtils.resized(image: image, target: .width(0)).size, image.size)
    XCTAssertEqual(ImageUtils.resized(image: image, target: .height(-10)).size, image.size)
    XCTAssertEqual(
      ImageUtils.resized(image: image, target: .maxSize(CGSize(width: 0, height: 50))).size,
      image.size
    )
  }
}
