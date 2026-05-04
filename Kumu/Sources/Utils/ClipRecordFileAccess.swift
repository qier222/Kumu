import Foundation
import Logging

enum ClipRecordFileAccess {
  private static let logger = Logger(label: "kumu.clip-record-file-access")

  final class ScopedURL: @unchecked Sendable {
    let url: URL
    let usedBookmark: Bool
    private let purpose: String
    private let lock = NSLock()
    private var isAccessing: Bool

    init(url: URL, usedBookmark: Bool, isAccessing: Bool, purpose: String) {
      self.url = url
      self.usedBookmark = usedBookmark
      self.isAccessing = isAccessing
      self.purpose = purpose
    }

    var isAccessingSecurityScopedResource: Bool {
      lock.lock()
      defer { lock.unlock() }
      return isAccessing
    }

    func stopAccessing() {
      lock.lock()
      defer { lock.unlock() }

      guard isAccessing else {
        return
      }

      url.stopAccessingSecurityScopedResource()
      isAccessing = false
      ClipRecordFileAccess.logger.debug(
        "🔐 已停止访问 security-scoped 文件: purpose=\(purpose), path=\(url.path), usedBookmark=\(usedBookmark)"
      )
    }

    deinit {
      stopAccessing()
    }
  }

  static func makeBookmarkData(for url: URL, purpose: String) -> Data? {
    let normalizedURL = FileUtils.normalizedFileURL(fromPath: url.path)
    let isAccessing = normalizedURL.startAccessingSecurityScopedResource()
    defer {
      if isAccessing {
        normalizedURL.stopAccessingSecurityScopedResource()
      }
    }

    do {
      let bookmarkData = try normalizedURL.bookmarkData(
        options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
        includingResourceValuesForKeys: nil,
        relativeTo: nil
      )
      logger.info(
        "🔖 已创建 security-scoped bookmark: purpose=\(purpose), path=\(normalizedURL.path), bytes=\(bookmarkData.count), temporaryAccess=\(isAccessing)"
      )
      return bookmarkData
    } catch {
      logger.error(
        "❌ 创建 security-scoped bookmark 失败: purpose=\(purpose), path=\(normalizedURL.path), temporaryAccess=\(isAccessing), error=\(error)"
      )
      return nil
    }
  }

  static func scopedURL(
    path: String,
    bookmarkData: Data?,
    purpose: String
  ) -> ScopedURL {
    if let bookmarkData {
      var isStale = false
      do {
        let resolvedURL = try URL(
          resolvingBookmarkData: bookmarkData,
          options: [.withSecurityScope],
          relativeTo: nil,
          bookmarkDataIsStale: &isStale
        )
        let isAccessing = resolvedURL.startAccessingSecurityScopedResource()
        if isStale {
          logger.warning(
            "⚠️ security-scoped bookmark 已过期: purpose=\(purpose), path=\(resolvedURL.path)"
          )
        }
        if isAccessing {
          logger.debug(
            "🔐 已通过 security-scoped bookmark 开始访问文件: purpose=\(purpose), path=\(resolvedURL.path)"
          )
        } else {
          logger.warning(
            "⚠️ security-scoped bookmark 解析成功但未获得访问权: purpose=\(purpose), path=\(resolvedURL.path)"
          )
        }
        return ScopedURL(
          url: resolvedURL,
          usedBookmark: true,
          isAccessing: isAccessing,
          purpose: purpose
        )
      } catch {
        logger.error(
          "❌ 解析 security-scoped bookmark 失败，将回退到路径访问: purpose=\(purpose), path=\(path), error=\(error)"
        )
      }
    }

    let url = FileUtils.normalizedFileURL(fromPath: path)
    let isAccessing = url.startAccessingSecurityScopedResource()
    if isAccessing {
      logger.debug("🔐 已通过路径开始访问 security-scoped 文件: purpose=\(purpose), path=\(url.path)")
    }
    return ScopedURL(url: url, usedBookmark: false, isAccessing: isAccessing, purpose: purpose)
  }

  static func scopedURL(for file: FileRecord, purpose: String) -> ScopedURL {
    scopedURL(
      path: file.path,
      bookmarkData: file.securityScopedBookmarkData,
      purpose: purpose
    )
  }
}
