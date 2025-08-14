import AppKit

enum ThumbnailDimension {
  case width(CGFloat)
  case height(CGFloat)
  case size(CGSize)
}

struct ImageUtils {
  static func resized(image: NSImage, target: ThumbnailDimension) -> NSImage {
    let originalSize = image.size
    var newSize = CGSize.zero

    switch target {
    case .size(let size):
      let aspectWidth = size.width / originalSize.width
      let aspectHeight = size.height / originalSize.height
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
    return ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "webp"].contains(ext)
  }
}
