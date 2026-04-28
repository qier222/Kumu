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
}
