import Foundation

enum FileUtilsError: Error {
  case fileNotFound
  case failedToGetSize(Error)
}

struct FileUtils {

  /// 获取文件大小（字节）
  static func fileSizeBytes(at url: URL) throws -> Int64 {
    guard FileManager.default.fileExists(atPath: url.path) else {
      throw FileUtilsError.fileNotFound
    }

    do {
      let resourceValues = try url.resourceValues(forKeys: [.fileSizeKey])
      return Int64(resourceValues.fileSize ?? 0)
    } catch {
      throw FileUtilsError.failedToGetSize(error)
    }
  }

  /// 计算目录大小（递归）
  static func directorySize(at url: URL) throws -> Int64 {
    guard FileManager.default.fileExists(atPath: url.path) else {
      throw FileUtilsError.fileNotFound
    }

    let resourceKeys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
    var totalSize: Int64 = 0
    if let enumerator = FileManager.default.enumerator(
      at: url,
      includingPropertiesForKeys: Array(resourceKeys),
      options: [],
      errorHandler: nil
    ) {
      for case let fileURL as URL in enumerator {
        if Task.isCancelled {
          break
        }
        guard
          let values = try? fileURL.resourceValues(forKeys: resourceKeys),
          values.isRegularFile == true,
          let size = values.fileSize
        else {
          continue
        }
        totalSize += Int64(size)
      }
    }
    return totalSize
  }

  /// 判断文件是否存在
  static func fileExists(at url: URL) -> Bool {
    return FileManager.default.fileExists(atPath: url.path)
  }

  /// 获取文件扩展名（不含 .）
  static func fileExtension(of url: URL) -> String {
    return url.pathExtension.lowercased()
  }

  static func filename(of url: URL) -> String {
    return String(url.path.split(separator: "/").last ?? "")
  }

  /// 将任意路径字符串标准化为文件 URL，处理以下情况：
  /// - 百分号编码（%20 等）
  /// - 带有 file:// 前缀的字符串
  /// - 未展开的 ~ 家目录
  /// - 符号链接与标准化
  static func normalizedFileURL(fromPath path: String) -> URL {
    let decoded = path.removingPercentEncoding ?? path

    if decoded.hasPrefix("file://"), let url = URL(string: decoded), url.isFileURL {
      return url.standardizedFileURL.resolvingSymlinksInPath()
    }

    let expanded = (decoded as NSString).expandingTildeInPath
    let url = URL(fileURLWithPath: expanded)
    return url.standardizedFileURL.resolvingSymlinksInPath()
  }
}

extension URL {
  func fileExtension() -> String {
    return FileUtils.fileExtension(of: self)
  }
}
