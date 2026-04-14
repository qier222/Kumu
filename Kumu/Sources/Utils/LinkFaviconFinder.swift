import FaviconFinder
import Foundation
import Logging
import SwiftSoup

struct LinkFaviconFinder {
  private static let logger = Logger(label: Constants.loggerLabel("link-favicon-finder"))

  static func fetchFaviconData(url: URL, prefetchedHTML: Document) async -> Data? {
    do {
      let faviconURL = try await FaviconFinder(
        url: url,
        configuration: .init(
          preferredSource: .html,
          preferences: [
            .html: FaviconFormatType.icon.rawValue,
            .ico: "favicon.ico",
          ],
          prefetchedHTML: prefetchedHTML,
          acceptHeaderImage: false
        )
      )
      .fetchFaviconURLs()
      .largest()

      let favicon = try await faviconURL.download()
      guard let image = favicon.image else {
        logger.warning("⚠️ FaviconFinder 返回了空图像: \(url.absoluteString)")
        return nil
      }

      logger.info("✅ FaviconFinder 命中图标: \(faviconURL.source.absoluteString)")
      return image.data
    } catch {
      logger.warning("⚠️ FaviconFinder 提取 favicon 失败: \(error.localizedDescription)")
      return nil
    }
  }
}
