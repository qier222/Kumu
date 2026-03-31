import AppKit

struct ImageFileStorage {
  static let shared = ImageFileStorage()

  private let storageDir: URL = {
    let folder = Constants.appSupportURL.appendingPathComponent("PasteboardImages")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
  }()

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
}
