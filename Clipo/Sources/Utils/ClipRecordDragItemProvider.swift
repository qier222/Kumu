import AppKit
import UniformTypeIdentifiers

enum ClipRecordDragItemProvider {
  static func make(for record: ClipRecord) -> NSItemProvider? {
    switch record.type {
    case .text, .color:
      return makeTextProvider(text: record.text)
    case .link:
      return makeLinkProvider(text: record.text)
    case .richText:
      return makeRichTextProvider(for: record)
    case .image:
      return makeImageProvider(for: record)
    case .files:
      return makeFilesProvider(files: record.files ?? [])
    }
  }

  private static func makeTextProvider(text: String?) -> NSItemProvider? {
    guard let text, !text.isEmpty else { return nil }
    return NSItemProvider(object: text as NSString)
  }

  private static func makeLinkProvider(text: String?) -> NSItemProvider? {
    guard let text, !text.isEmpty else { return nil }

    let provider = NSItemProvider(object: text as NSString)
    if let url = URL(string: text) {
      provider.registerObject(url as NSURL, visibility: .all)
    }
    return provider
  }

  private static func makeRichTextProvider(for record: ClipRecord) -> NSItemProvider? {
    guard let richText = record.richText, !richText.isEmpty else {
      return makeTextProvider(text: record.text)
    }

    let provider = NSItemProvider()
    var hasRepresentation = false

    if let plainText = record.text, !plainText.isEmpty {
      provider.registerObject(plainText as NSString, visibility: .all)
      hasRepresentation = true
    }

    switch record.richTextFormat ?? .rtf {
    case .rtf:
      guard let data = richText.data(using: .utf8) else { break }
      provider.registerDataRepresentation(forTypeIdentifier: UTType.rtf.identifier, visibility: .all)
      { completion in
        completion(data, nil)
        return nil
      }
      hasRepresentation = true
    case .html:
      guard let data = richText.data(using: .utf8) else { break }
      provider.registerDataRepresentation(
        forTypeIdentifier: UTType.html.identifier,
        visibility: .all
      ) { completion in
        completion(data, nil)
        return nil
      }
      hasRepresentation = true
    }

    if hasRepresentation {
      return provider
    }

    return makeTextProvider(text: record.text)
  }

  private static func makeImageProvider(for record: ClipRecord) -> NSItemProvider? {
    if let filePath = record.imageFilePath,
      let image = NSImage(contentsOfFile: filePath)
    {
      return NSItemProvider(object: image)
    }

    if let thumbnail = record.imageThumbnail,
      let image = NSImage(data: thumbnail)
    {
      return NSItemProvider(object: image)
    }

    return nil
  }

  private static func makeFilesProvider(files: [FileRecord]) -> NSItemProvider? {
    let urls = files
      .map { URL(fileURLWithPath: $0.path) }
      .filter { FileManager.default.fileExists(atPath: $0.path) }

    guard let firstURL = urls.first else { return nil }
    let provider = NSItemProvider(contentsOf: firstURL) ?? NSItemProvider(object: firstURL as NSURL)

    let fileListText = urls.map(\.path).joined(separator: "\n")
    provider.registerObject(fileListText as NSString, visibility: .all)
    provider.suggestedName =
      urls.count == 1 ? firstURL.lastPathComponent : "\(urls.count) files"
    return provider
  }
}
