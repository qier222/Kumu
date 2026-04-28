import AppKit
import UniformTypeIdentifiers

enum ImageDimension {
  case width(CGFloat)
  case height(CGFloat)
  case maxSize(CGSize)
}

struct ImageUtils {
  private static let fallbackImageFileExtensions: Set<String> = [
    "jpg", "jpeg", "png", "gif", "heic", "heif", "bmp", "webp", "tiff", "tif", "avif",
  ]

  static func resized(image: NSImage, target: ImageDimension) -> NSImage {
    let originalSize = image.size
    var newSize = CGSize.zero

    switch target {
    case .maxSize(let maxSize):
      let aspectWidth = maxSize.width / originalSize.width
      let aspectHeight = maxSize.height / originalSize.height
      let scale = min(aspectWidth, aspectHeight)
      newSize = CGSize(
        width: originalSize.width * scale,
        height: originalSize.height * scale)
    case .width(let width):
      let scale = width / originalSize.width
      newSize = CGSize(width: width, height: originalSize.height * scale)
    case .height(let height):
      let scale = height / originalSize.height
      newSize = CGSize(width: originalSize.width * scale, height: height)
    }

    let thumbnail = NSImage(size: newSize)
    thumbnail.lockFocus()
    image.draw(
      in: NSRect(origin: .zero, size: newSize),
      from: NSRect(origin: .zero, size: originalSize),
      operation: .copy,
      fraction: 1.0)
    thumbnail.unlockFocus()

    return thumbnail
  }

  static func isImageFileExtension(_ ext: String) -> Bool {
    let normalizedExtension = ext
      .trimmingCharacters(in: CharacterSet(charactersIn: "."))
      .lowercased()

    guard !normalizedExtension.isEmpty else {
      return false
    }

    if let type = UTType(filenameExtension: normalizedExtension), type.conforms(to: .image) {
      return true
    }

    return fallbackImageFileExtensions.contains(normalizedExtension)
  }
}

extension NSImage {
  func resized(_ size: ImageDimension) -> NSImage {
    return ImageUtils.resized(image: self, target: size)
  }
}
