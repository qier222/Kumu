import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ThumbnailDataFactory {
  private static let jpegQuality = 0.82

  static func imageCardData(from source: CGImageSource) -> Data? {
    guard let image = thumbnailImage(from: source, maxPixelSize: imageCardMaximumPixelSize) else {
      return nil
    }

    guard let fittedImage = aspectFit(image, maximumSize: imageCardMaximumSize) else {
      return nil
    }

    return encodedImageData(from: fittedImage, preservesTransparency: true)
  }

  static func imageCardData(from image: CGImage) -> Data? {
    guard let fittedImage = aspectFit(image, maximumSize: imageCardMaximumSize) else {
      return nil
    }

    return encodedImageData(from: fittedImage, preservesTransparency: true)
  }

  static func linkPreviewData(from data: Data) -> Data? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = thumbnailImage(from: source, maxPixelSize: linkPreviewMaximumPixelSize)
    else {
      return nil
    }

    return linkPreviewData(from: image)
  }

  static func linkPreviewData(from image: CGImage) -> Data? {
    guard let croppedImage = centerCrop(image, targetAspectRatio: linkPreviewMaximumSize.aspectRatio),
      let fittedImage = aspectFit(croppedImage, maximumSize: linkPreviewMaximumSize)
    else {
      return nil
    }

    return encodedImageData(from: fittedImage, preservesTransparency: false)
  }

  static func videoCoverData(from data: Data) -> Data? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = thumbnailImage(from: source, maxPixelSize: videoCoverMaximumPixelSize)
    else {
      return nil
    }

    return videoCoverData(from: image)
  }

  static func videoCoverData(from image: CGImage) -> Data? {
    guard
      let croppedImage = centerCrop(image, targetAspectRatio: videoCoverMaximumSize.aspectRatio),
      let fittedImage = aspectFit(croppedImage, maximumSize: videoCoverMaximumSize)
    else {
      return nil
    }

    return encodedImageData(from: fittedImage, preservesTransparency: false)
  }

  private static var imageCardMaximumSize: CGSize {
    CGSize(width: UISizes.CardContentWidth * 2, height: 164 * 2)
  }

  private static var linkPreviewMaximumSize: CGSize {
    CGSize(width: UISizes.CardContentWidth * 2, height: 132 * 2)
  }

  static var videoCoverMaximumSize: CGSize {
    CGSize(width: UISizes.CardContentWidth * 2, height: 128 * 2)
  }

  private static var imageCardMaximumPixelSize: Int {
    Int(max(imageCardMaximumSize.width, imageCardMaximumSize.height).rounded(.up))
  }

  private static var linkPreviewMaximumPixelSize: Int {
    Int(max(linkPreviewMaximumSize.width, linkPreviewMaximumSize.height).rounded(.up))
  }

  private static var videoCoverMaximumPixelSize: Int {
    Int(max(videoCoverMaximumSize.width, videoCoverMaximumSize.height).rounded(.up))
  }

  private static func thumbnailImage(from source: CGImageSource, maxPixelSize: Int) -> CGImage? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: max(maxPixelSize, 1),
    ]

    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }

  private static func aspectFit(_ image: CGImage, maximumSize: CGSize) -> CGImage? {
    let width = CGFloat(image.width)
    let height = CGFloat(image.height)
    guard width > 0, height > 0, maximumSize.width > 0, maximumSize.height > 0 else {
      return nil
    }

    let scale = min(maximumSize.width / width, maximumSize.height / height, 1)
    guard scale < 1 else {
      return image
    }

    return redraw(
      image,
      size: CGSize(
        width: max((width * scale).rounded(), 1),
        height: max((height * scale).rounded(), 1)
      ),
      backgroundColor: nil
    )
  }

  private static func centerCrop(_ image: CGImage, targetAspectRatio: CGFloat) -> CGImage? {
    let width = CGFloat(image.width)
    let height = CGFloat(image.height)
    guard width > 0, height > 0, targetAspectRatio > 0 else {
      return nil
    }

    let sourceAspectRatio = width / height
    let cropRect: CGRect
    if sourceAspectRatio > targetAspectRatio {
      let cropWidth = height * targetAspectRatio
      cropRect = CGRect(x: (width - cropWidth) / 2, y: 0, width: cropWidth, height: height)
    } else {
      let cropHeight = width / targetAspectRatio
      cropRect = CGRect(x: 0, y: (height - cropHeight) / 2, width: width, height: cropHeight)
    }

    let imageRect = CGRect(x: 0, y: 0, width: width, height: height)
    return image.cropping(to: cropRect.integral.intersection(imageRect))
  }

  private static func encodedImageData(
    from image: CGImage,
    preservesTransparency: Bool
  ) -> Data? {
    if preservesTransparency, image.containsTransparentPixels {
      return encodedImageData(from: image, type: UTType.png.identifier as CFString, properties: nil)
    }

    let opaqueImage = image.hasAlphaChannel ? redraw(image, size: image.size, backgroundColor: .white) : image
    guard let opaqueImage else {
      return nil
    }

    let properties: [CFString: Any] = [
      kCGImageDestinationLossyCompressionQuality: jpegQuality
    ]
    return encodedImageData(
      from: opaqueImage,
      type: UTType.jpeg.identifier as CFString,
      properties: properties as CFDictionary
    )
  }

  private static func encodedImageData(
    from image: CGImage,
    type: CFString,
    properties: CFDictionary?
  ) -> Data? {
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(data, type, 1, nil) else {
      return nil
    }

    CGImageDestinationAddImage(destination, image, properties)
    guard CGImageDestinationFinalize(destination) else {
      return nil
    }

    return data as Data
  }

  private static func redraw(
    _ image: CGImage,
    size: CGSize,
    backgroundColor: CGColor?
  ) -> CGImage? {
    let targetWidth = max(Int(size.width.rounded()), 1)
    let targetHeight = max(Int(size.height.rounded()), 1)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

    guard
      let context = CGContext(
        data: nil,
        width: targetWidth,
        height: targetHeight,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
      )
    else {
      return nil
    }

    if let backgroundColor {
      context.setFillColor(backgroundColor)
      context.fill(CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
    }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
    return context.makeImage()
  }
}

private extension CGImage {
  var size: CGSize {
    CGSize(width: width, height: height)
  }

  var hasAlphaChannel: Bool {
    switch alphaInfo {
    case .alphaOnly, .first, .last, .premultipliedFirst, .premultipliedLast:
      return true
    case .none, .noneSkipFirst, .noneSkipLast:
      return false
    @unknown default:
      return false
    }
  }

  var containsTransparentPixels: Bool {
    guard hasAlphaChannel else {
      return false
    }

    let targetWidth = width
    let targetHeight = height
    let byteCount = targetWidth * targetHeight * 4
    var pixels = [UInt8](repeating: 0, count: byteCount)
    let rendered = pixels.withUnsafeMutableBytes { buffer in
      guard let context = CGContext(
        data: buffer.baseAddress,
        width: targetWidth,
        height: targetHeight,
        bitsPerComponent: 8,
        bytesPerRow: targetWidth * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ) else {
        return false
      }

      context.draw(self, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
      return true
    }

    guard rendered else {
      return true
    }

    return stride(from: 3, to: pixels.count, by: 4).contains { pixels[$0] < 255 }
  }
}

private extension CGSize {
  var aspectRatio: CGFloat {
    width / height
  }
}
