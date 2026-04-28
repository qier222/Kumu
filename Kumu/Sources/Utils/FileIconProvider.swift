import AppKit

struct FileIconProvider {
  private static var finderIconCache: [String: NSImage] = [:]

  // 扩展名集合 -> SF Symbol 名
  private static let mapping: [Set<String>: String] = [
    // 图片
    ["jpg", "jpeg", "png", "gif", "heic", "heif", "bmp", "webp", "tiff", "tif", "avif"]: "photo",

    // 电子书
    [
      "pdf", "epub", "kepub", "mobi", "azw", "azw1", "azw3", "azw4", "kf8", "kfx", "ibooks",
      "ibooksbook",
    ]: "book.closed",

    // 文本
    ["txt", "md", "rtf"]: "text.document",

    // 富文本
    [
      "doc", "docx", "xls", "xlsx", "ppt", "pptx",
      "odt", "odp", "ods", "odg", "odc", "odf",
    ]: "richtext.page",

    // 音频
    [
      "mp3", "wav", "flac", "alac", "ape", "aiff", "aif", "aac", "m4a", "ogg", "oga", "wma", "pcm",
      "opus",
    ]:
      "waveform",

    // 视频
    ["mp4", "m4v", "mov", "webm", "mkv", "avi", "wmv", "flv", "mts", "m2ts"]: "film",

    // 压缩包
    [
      "zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "tbz2", "xz", "txz", "7zip", "iso", "dmg",
      "xip",
    ]:
      "zipper.page",

    // 文件夹
    ["directory"]: "folder",
  ]

  // fallback 图标
  private static let fallbackSymbol = "document"

  static func icon(for fileExtension: String?) -> String {
    let ext = fileExtension?.lowercased() ?? ""

    for (extSet, symbolName) in mapping where extSet.contains(ext) {
      return symbolName
    }

    return fallbackSymbol
  }

  static func finderIcon(forPath path: String, size: CGFloat) -> NSImage {
    let fileURL = FileUtils.normalizedFileURL(fromPath: path)
    let cacheKey = "\(fileURL.path)#\(Int(size))"

    if let cachedIcon = finderIconCache[cacheKey] {
      return cachedIcon
    }

    let icon = NSWorkspace.shared.icon(forFile: fileURL.path)
    icon.size = NSSize(width: size, height: size)
    finderIconCache[cacheKey] = icon
    return icon
  }
}
