import AppKit

struct FileIconProvider {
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
    ["mp4", "mov", "webm", "mkv", "avi", "wmv", "flv", "mts", "m2ts"]: "film",

    // 压缩包
    ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "tbz2", "xz", "txz", "7zip", "iso", "dmg"]:
      "zipper.page",

  ]

  // fallback 图标
  private static let fallbackSymbol = "document"

  static func icon(for fileExtension: String?) -> NSImage {
    let ext = fileExtension?.lowercased() ?? ""

    for (extSet, symbolName) in mapping where extSet.contains(ext) {
      return NSImage(systemSymbolName: symbolName, accessibilityDescription: ext)!
    }

    return NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: "file")!
  }
}
