import AppKit
import Foundation
import Logging
import SwiftSoup

struct WebpageMeta {
  var title: String?
  var image: Data?
  var favicon: Data?
}

struct HtmlUtils {
  static let logger = Logger(label: "com.getclipo.html-utils")

  static func getWebpageMetaFromURLSession(url: String) async -> WebpageMeta? {
    logger.info("🌐 开始获取网页元数据: \(url)")

    let document = await fetchHTML(url)

    guard let document: Document = document else {
      return nil
    }

    var title = getTitle(document)
    var imageUrl = getWebpageImageUrl(document)
    var faviconUrl = getFavicon(document)

    if TwitterSpiderBoy.isTwitterURL(url) {
      let twitterDocument = TwitterSpiderBoy.getDocument(url: url)
      if let twitterDocument = twitterDocument {
        title = getTitle(twitterDocument)
        imageUrl = getWebpageImageUrl(twitterDocument)
        faviconUrl = getFavicon(twitterDocument)
      }
    }

    if YouTubeSpiderBoy.isYouTubeURL(url) {
      if YouTubeSpiderBoy.isContainVideoId(url: url) {
        let youtubeMetadata = YouTubeSpiderBoy.getYoutubeVideoMetadata(url: url)
        return youtubeMetadata
      } else {
        return nil  // 交给 webview 去处理
      }
    }

    var image: Data? = nil
    if let imageUrl = imageUrl {
      image = await fetchImage(imageUrl, baseURL: url)
    }
    var favicon: Data? = nil
    if let faviconUrl = faviconUrl {
      favicon = await fetchImage(faviconUrl, baseURL: url)
    }

    return WebpageMeta(title: title, image: image, favicon: favicon)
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
      if !title.isEmpty {
        return title
      }
    } catch {
      logger.error("🧾 Failed to get title: \(error.localizedDescription)")
    }

    let ogTitle = try? doc.select("meta[name=title]").attr("content")
    if let ogTitle = ogTitle, !ogTitle.isEmpty {
      return ogTitle
    }

    let twitterTitle = try? doc.select("meta[name=twitter:title]").attr("content")
    if let twitterTitle = twitterTitle, !twitterTitle.isEmpty {
      return twitterTitle
    }

    return nil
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

  static func fetchImage(_ urlString: String, baseURL: String? = nil) async -> Data? {
    // 处理相对路径，转换为绝对路径
    let absoluteURLString: String
    if let baseURL = baseURL, !urlString.hasPrefix("http") {
      // 如果是相对路径，需要与 baseURL 组合
      if urlString.hasPrefix("/") {
        // 绝对路径，只需要域名
        if let url = URL(string: baseURL), let scheme = url.scheme, let host = url.host {
          absoluteURLString = "\(scheme)://\(host)\(urlString)"
        } else {
          absoluteURLString = urlString
        }
      } else {
        // 相对路径，需要完整路径
        if let baseURLObj = URL(string: baseURL) {
          absoluteURLString = baseURLObj.appendingPathComponent(urlString).absoluteString
        } else {
          absoluteURLString = urlString
        }
      }
    } else {
      absoluteURLString = urlString
    }

    guard let url = URL(string: absoluteURLString) else {
      logger.error("❌ Invalid image URL: \(absoluteURLString)")
      return nil
    }

    var request = URLRequest(url: url)
    request.setValue(
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
      forHTTPHeaderField: "User-Agent")
    request.setValue(url.host ?? "", forHTTPHeaderField: "Referer")

    do {
      let (data, _) = try await URLSession.shared.data(for: request)

      // 检查是否为 ICO 格式，如果是则转换为 PNG
      if isICOFormat(data) {
        logger.info("🔄 Converting ICO favicon to PNG format")
        if let pngData = convertICOToPNG(data) {
          return pngData
        } else {
          logger.warning("⚠️ Failed to convert ICO to PNG, returning original data")
        }
      }

      return data
    } catch {
      logger.error("🌐 Failed to fetch image: \(error.localizedDescription)")
      return nil
    }
  }

  /// 检测数据是否为 ICO 格式
  private static func isICOFormat(_ data: Data) -> Bool {
    guard data.count >= 4 else { return false }

    // ICO 文件头：前 4 字节应该是 0x00000100
    let header = data.prefix(4)
    return header == Data([0x00, 0x00, 0x01, 0x00])
  }

  /// 将 ICO 格式转换为 PNG 格式
  private static func convertICOToPNG(_ icoData: Data) -> Data? {
    guard let image = NSImage(data: icoData) else {
      logger.error("❌ Failed to create NSImage from ICO data")
      return nil
    }

    // 获取最佳尺寸的图片（通常 ICO 包含多个尺寸）
    let sizes = [16, 32, 48, 64, 128, 256]
    var bestImage: NSImage?
    var bestSize: Int = 0

    for size in sizes {
      if let representation = image.bestRepresentation(
        for: NSRect(x: 0, y: 0, width: size, height: size), context: nil, hints: nil)
      {
        let newImage = NSImage(size: NSSize(width: size, height: size))
        newImage.addRepresentation(representation)
        bestImage = newImage
        bestSize = size
        break
      }
    }

    guard let finalImage = bestImage else {
      logger.error("❌ Failed to get best representation from ICO")
      return nil
    }

    // 转换为 PNG 数据
    guard let tiffData = finalImage.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData),
      let pngData = bitmap.representation(using: .png, properties: [:])
    else {
      logger.error("❌ Failed to convert image to PNG format")
      return nil
    }

    logger.info("✅ Successfully converted ICO to PNG (size: \(bestSize)x\(bestSize))")
    return pngData
  }

  private static func getFavicon(_ doc: Document) -> String? {
    let favicon = try? doc.select("link[rel=icon]").attr("href")
    if let favicon = favicon, !favicon.isEmpty {
      return favicon
    }

    let appleTouchIcon = try? doc.select("link[rel=apple-touch-icon]").attr("href")
    if let appleTouchIcon = appleTouchIcon, !appleTouchIcon.isEmpty {
      return appleTouchIcon
    }

    let shortcutIcon = try? doc.select("link[rel=shortcut icon]").attr("href")
    if let shortcutIcon = shortcutIcon, !shortcutIcon.isEmpty {
      return shortcutIcon
    }

    return nil
  }
}
