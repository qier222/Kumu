import Foundation

struct DataSizeUtils {
  private static let formatterThreadKey = "kumu.data-size-formatter"

  static func formatBytesToReadableSize(_ bytes: Int64) -> String {
    let formatter: ByteCountFormatter
    if let cachedFormatter = Thread.current.threadDictionary[formatterThreadKey]
      as? ByteCountFormatter
    {
      formatter = cachedFormatter
    } else {
      let newFormatter = ByteCountFormatter()
      newFormatter.allowedUnits = [.useKB, .useMB, .useGB]
      newFormatter.countStyle = .file
      Thread.current.threadDictionary[formatterThreadKey] = newFormatter
      formatter = newFormatter
    }
    return formatter.string(fromByteCount: bytes)
  }
}
