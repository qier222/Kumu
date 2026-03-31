import AppKit
import Foundation
import Logging

struct IcoImageUtils {
  static let logger = Logger(label: Constants.loggerLabel("ico-image-utils"))

  /// 检测数据是否为 ICO 格式
  static func isICOFormat(_ data: Data) -> Bool {
    guard data.count >= 4 else { return false }

    // ICO 文件头：前 4 字节应该是 0x00000100
    let header = data.prefix(4)
    return header == Data([0x00, 0x00, 0x01, 0x00])
  }

  /// 将 ICO 格式转换为 PNG 格式
  static func convertICOToPNG(_ icoData: Data) -> Data? {
    guard let image = NSImage(data: icoData) else {
      logger.error("❌ Failed to create NSImage from ICO data")
      return nil
    }

    // 获取最佳尺寸的图片（通常 ICO 包含多个尺寸）
    let sizes = [16, 32, 48, 64, 128, 256]
    var bestImage: NSImage?
    var bestSize: Int = 0

    for size in sizes {
      if let representation = image.bestRepresentation(
        for: NSRect(x: 0, y: 0, width: size, height: size), context: nil, hints: nil)
      {
        let newImage = NSImage(size: NSSize(width: size, height: size))
        newImage.addRepresentation(representation)
        bestImage = newImage
        bestSize = size
        break
      }
    }

    guard let finalImage = bestImage else {
      logger.error("❌ Failed to get best representation from ICO")
      return nil
    }

    // 转换为 PNG 数据
    guard let tiffData = finalImage.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData),
      let pngData = bitmap.representation(using: .png, properties: [:])
    else {
      logger.error("❌ Failed to convert image to PNG format")
      return nil
    }

    logger.info("✅ Successfully converted ICO to PNG (size: \(bestSize)x\(bestSize))")
    return pngData
  }
}
