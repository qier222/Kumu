import Foundation
import Logging
import SwiftSoup

struct LinkFaviconFinder {
  private static let logger = Logger(label: Constants.loggerLabel("link-favicon-finder"))

  struct FaviconCandidate: Equatable {
    let url: URL
    let sizeScore: Double
    let sourceOrder: Int
  }

  static func fetchFaviconData(url: URL, prefetchedHTML: Document? = nil) async -> Data? {
    guard let siteURL = siteURL(for: url) else {
      logger.warning("⚠️ 无法生成站点 favicon URL: \(url.absoluteString)")
      return nil
    }

    let document: Document?
    if shouldUsePrefetchedHTML(for: url), let prefetchedHTML {
      document = prefetchedHTML
    } else {
      document = await Request.fetchHTML(siteURL.absoluteString)
    }

    if let document,
      let faviconURL = try? faviconCandidates(in: document, baseURL: siteURL).first?.url,
      let favicon = await Request.fetchImage(
        faviconURL.absoluteString, baseURL: siteURL.absoluteString)
    {
      logger.info("✅ 命中站点 favicon: \(faviconURL.absoluteString)")
      return favicon
    }

    let fallbackURL = siteURL.appendingPathComponent("favicon.ico")
    if let favicon = await Request.fetchImage(fallbackURL.absoluteString) {
      logger.info("✅ 使用站点 favicon fallback: \(fallbackURL.absoluteString)")
      return favicon
    }

    logger.warning("⚠️ 提取站点 favicon 失败: \(siteURL.absoluteString)")
    return nil
  }

  static func siteURL(for url: URL) -> URL? {
    guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true),
      components.scheme != nil,
      components.host != nil
    else {
      return nil
    }

    components.user = nil
    components.password = nil
    components.path = "/"
    components.query = nil
    components.fragment = nil
    return components.url
  }

  static func faviconCandidates(in document: Document, baseURL: URL) throws -> [FaviconCandidate] {
    guard let head = document.head() else { return [] }

    var candidates: [FaviconCandidate] = []
    for (index, link) in try head.select("link").array().enumerated() {
      let rel = try link.attr("rel")
      guard isFaviconRel(rel) else { continue }

      let href = try link.attr("href")
      guard !href.isEmpty,
        let url = URL(string: href, relativeTo: baseURL)?.absoluteURL
      else {
        continue
      }

      candidates.append(
        FaviconCandidate(
          url: url,
          sizeScore: sizeScore(from: try link.attr("sizes")),
          sourceOrder: index
        ))
    }

    return candidates.sorted { lhs, rhs in
      if lhs.sizeScore != rhs.sizeScore {
        return lhs.sizeScore > rhs.sizeScore
      }
      return lhs.sourceOrder < rhs.sourceOrder
    }
  }
}

private extension LinkFaviconFinder {
  static func shouldUsePrefetchedHTML(for url: URL) -> Bool {
    guard url.query == nil, url.fragment == nil else { return false }
    return url.path.isEmpty || url.path == "/"
  }

  static func isFaviconRel(_ rel: String) -> Bool {
    let tokens = rel
      .lowercased()
      .split(whereSeparator: \.isWhitespace)
      .map(String.init)
    return tokens.contains("icon")
      || tokens.contains("apple-touch-icon")
      || tokens.contains("apple-touch-icon-precomposed")
      || tokens.contains("mask-icon")
  }

  static func sizeScore(from sizes: String) -> Double {
    sizes
      .lowercased()
      .split(whereSeparator: \.isWhitespace)
      .compactMap { size -> Double? in
        let parts = size.split(separator: "x")
        guard parts.count == 2,
          let width = Double(parts[0]),
          let height = Double(parts[1])
        else {
          return nil
        }
        return width * height
      }
      .max() ?? 0
  }
}
