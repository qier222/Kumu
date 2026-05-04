import AppKit
import ImageIO
import UniformTypeIdentifiers

struct ImageFileStorage {
  static let shared = ImageFileStorage()

  private let storageDir: URL = {
    let folder = Constants.appSupportURL.appendingPathComponent("PasteboardImages")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
  }()

  func saveImageData(_ data: Data, id: UUID, imageFormat: ImageFormat?) -> String? {
    let fileExtension = imageFormat?.rawValue ?? Self.fileExtension(for: data) ?? "image"
    let url = storageDir.appendingPathComponent("\(id).\(fileExtension)")

    do {
      try data.write(to: url, options: .atomic)
      return url.path
    } catch {
      return nil
    }
  }

  func saveImage(_ image: NSImage, id: UUID) -> String? {
    let url = storageDir.appendingPathComponent("\(id).png")
    guard let tiffData = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData),
      let pngData = bitmap.representation(using: .png, properties: [:])
    else {
      return nil
    }
    try? pngData.write(to: url)
    return url.path
  }

  func loadImage(path: String) -> NSImage? {
    NSImage(contentsOfFile: path)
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
