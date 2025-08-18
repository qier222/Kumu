import Foundation
import Logging
import SwiftSoup

struct WebpageMeta {
  var title: String
  var image: Data?
}

struct HtmlUtils {
  static let logger = Logger(label: "com.getclipo.html-utils")

  static func getWebpageMeta(url: String) async -> WebpageMeta? {
    let document = await fetchHTML(url)
    guard let document = document else {
      return nil
    }

    let title = getTitle(document)
    guard let title = title else {
      return nil
    }

    let image = getWebpageImageUrl(document)
    if let image = image {
      let imageData = await fetchImage(image)
      return WebpageMeta(title: title, image: imageData)
    }

    return WebpageMeta(title: title)
  }

  static func fetchHTML(_ urlString: String) async -> Document? {
    guard let url = URL(string: urlString) else {
      logger.error("❌ Invalid URL: \(urlString)")
      return nil
    }

    do {
      let (data, _) = try await URLSession.shared.data(from: url)
      guard let html = String(data: data, encoding: .utf8) else {
        logger.warning("⚠️ Failed to decode HTML as UTF-8 for URL: \(urlString)")
        return nil
      }
      return try? SwiftSoup.parse(html)
    } catch {
      logger.error("🌐 Failed to fetch HTML: \(error.localizedDescription)")
      return nil
    }
  }

  private static func getTitle(_ doc: Document) -> String? {
    do {
      let title = try doc.title()
      return title.isEmpty ? nil : title
    } catch {
      logger.error("🧾 Failed to get title: \(error.localizedDescription)")
      return nil
    }
  }

  private static func getWebpageImageUrl(_ doc: Document) -> String? {
    if let ogImage = try? doc.select("meta[property=og:image]").attr("content"), !ogImage.isEmpty {
      return ogImage
    }
    if let twitterImage = try? doc.select("meta[name=twitter:image]").attr("content"),
      !twitterImage.isEmpty
    {
      return twitterImage
    }
    return nil
  }

  private static func fetchImage(_ url: String) async -> Data? {
    guard let url = URL(string: url) else {
      return nil
    }

    var request = URLRequest(url: url)
    request.setValue(
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
      forHTTPHeaderField: "User-Agent")
    request.setValue(url.host ?? "", forHTTPHeaderField: "Referer")

    do {
      let (data, _) = try await URLSession.shared.data(for: request)
      return data
    } catch {
      logger.error("🌐 Failed to fetch image: \(error.localizedDescription)")
      return nil
    }
  }
}
