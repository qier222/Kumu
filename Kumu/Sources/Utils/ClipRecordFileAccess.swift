import Foundation

enum ClipRecordFileAccess {
  static func resolvedURL(path: String) -> URL {
    FileUtils.normalizedFileURL(fromPath: path)
  }

  static func resolvedURL(for file: FileRecord) -> URL {
    resolvedURL(path: file.path)
  }
}
