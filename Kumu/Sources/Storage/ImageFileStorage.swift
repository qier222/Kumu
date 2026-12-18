import AppKit
import ImageIO
import Logging
import UniformTypeIdentifiers

struct ImageFileStorage {
  static let shared = ImageFileStorage()
  private let logger = Logger(label: "kumu.image-file-storage")

  private let storageDir: URL
  private let fileManager: FileManager

  init(
    storageDir: URL = Constants.appSupportURL.appendingPathComponent("PasteboardImages"),
    fileManager: FileManager = .default
  ) {
    self.storageDir = storageDir
    self.fileManager = fileManager
    try? fileManager.createDirectory(at: storageDir, withIntermediateDirectories: true)
  }

  func saveImageData(_ data: Data, id: UUID, imageFormat: ImageFormat?) -> String? {
    let fileExtension = imageFormat?.rawValue ?? Self.fileExtension(for: data) ?? "image"
    let url = storageDir.appendingPathComponent("\(id).\(fileExtension)")

    do {
      try data.write(to: url, options: .atomic)
      logger.info(
        "🖼️ 原始图片数据已保存: recordID=\(id.uuidString), path=\(url.path), bytes=\(data.count), format=\(fileExtension)"
      )
      return url.path
    } catch {
      logger.error(
        "❌ 原始图片数据保存失败: recordID=\(id.uuidString), path=\(url.path), bytes=\(data.count), error=\(error)"
      )
      return nil
    }
  }

  func saveImage(_ image: NSImage, id: UUID) -> String? {
    let url = storageDir.appendingPathComponent("\(id).png")
    guard let tiffData = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData),
      let pngData = bitmap.representation(using: .png, properties: [:])
    else {
      logger.error("❌ 图片 PNG 回退编码失败: recordID=\(id.uuidString)")
      return nil
    }

    do {
      try pngData.write(to: url, options: .atomic)
      logger.warning(
        "⚠️ 使用 PNG 重绘副本保存图片: recordID=\(id.uuidString), path=\(url.path), bytes=\(pngData.count)"
      )
      return url.path
    } catch {
      logger.error(
        "❌ 图片 PNG 回退保存失败: recordID=\(id.uuidString), path=\(url.path), bytes=\(pngData.count), error=\(error)"
      )
      return nil
    }
  }

  func loadImage(path: String) -> NSImage? {
    NSImage(contentsOfFile: path)
  }

  func deleteManagedImage(atPath path: String) {
    let fileURL = URL(fileURLWithPath: path).standardizedFileURL
    guard fileURL.deletingLastPathComponent() == storageDir.standardizedFileURL else {
      return
    }
    try? fileManager.removeItem(at: fileURL)
  }

  private static func fileExtension(for data: Data) -> String? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let type = CGImageSourceGetType(source),
      let uniformType = UTType(type as String)
    else {
      return nil
    }

    return uniformType.preferredFilenameExtension
  }
}
