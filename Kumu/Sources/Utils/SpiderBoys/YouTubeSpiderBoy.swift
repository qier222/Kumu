import Foundation
import Logging
import SwiftSoup

struct YouTubeSpiderBoy {
  static let logger = Logger(label: Constants.loggerLabel("youtube-spider-boy"))
  static func getYoutubeVideoMetadata(url: String) async -> WebpageMetadata? {
    logger.info("🎬 获取 YouTube 元数据: \(url)")

    // 仅处理 youtube.com 域名
    guard isYouTubeURL(url) else {
      logger.warning("🚫 非 YouTube 链接: \(url)")
      return nil
    }

    guard let oembedURL = makeOEmbedURL(for: url) else {
      logger.error("❌ 组装 oEmbed URL 失败: \(url)")
      return nil
    }

    let oembedRequest = makeDefaultRequest(url: oembedURL)
    guard let data = await Request.fetch(request: oembedRequest) else {
      logger.error("❌ 获取 oEmbed 数据失败: \(oembedURL.absoluteString)")
      return nil
    }

    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase

    guard let oembed = try? decoder.decode(OEmbedResponse.self, from: data) else {
      logger.error("❌ 解析 oEmbed JSON 失败")
      return nil
    }

    // 缩略图：优先使用 i.ytimg.com 基于视频 ID 的 maxresdefault.jpg，失败则回退到 oEmbed 提供的 thumbnail_url
    var imageData: Data?
    if let videoId = extractVideoId(from: url),
      let preferredURL = URL(string: "https://i.ytimg.com/vi/\(videoId)/maxresdefault.jpg")
    {
      let preferredReq = makeImageRequest(url: preferredURL)
      imageData = await Request.fetch(request: preferredReq)
      if imageData == nil {
        logger.warning("⚠️ 获取高分辨率缩略图失败: \(preferredURL.absoluteString)")
      }
    }
    if imageData == nil, let thumbnail = oembed.thumbnailUrl,
      let thumbnailURL = URL(string: thumbnail)
    {
      let fallbackReq = makeImageRequest(url: thumbnailURL)
      imageData = await Request.fetch(request: fallbackReq)
      if imageData == nil { logger.warning("⚠️ 获取缩略图失败: \(thumbnail)") }
    }

    // favicon：优先使用 providerUrl + /favicon.ico，否则回退到 youtube.com/favicon.ico
    var faviconData: Data?
    let faviconURL: URL = {
      if let provider = oembed.providerUrl, let base = URL(string: provider) {
        return URL(string: "/favicon.ico", relativeTo: base)?.absoluteURL
          ?? URL(string: "https://www.youtube.com/favicon.ico")!
      }
      return URL(string: "https://www.youtube.com/favicon.ico")!
    }()

    let favReq = makeDefaultRequest(url: faviconURL)
    faviconData = await Request.fetch(request: favReq)
    if faviconData == nil { logger.warning("⚠️ 获取 favicon 失败: \(faviconURL.absoluteString)") }

    return WebpageMetadata(title: oembed.title, image: imageData, favicon: faviconData)
  }

  static func isYouTubeURL(_ url: String) -> Bool {
    let effectiveURL = URL(string: url)
    guard let host = effectiveURL?.host?.lowercased() else { return false }
    return host == "youtube.com" || host == "www.youtube.com"
      || host == "youtu.be" || host == "www.youtu.be"
  }

  static func isContainVideoId(url: String) -> Bool {
    guard let videoId = extractVideoId(from: url) else { return false }
    return videoId.count > 0
  }

  // MARK: - Helpers
  private static func makeOEmbedURL(for videoURL: String) -> URL? {
    guard let videoId = extractVideoId(from: videoURL) else {
      logger.error("❌ 提取 YouTube 视频 ID 失败: \(videoURL)")
      return nil
    }

    let canonicalWatch = "https://www.youtube.com/watch?v=\(videoId)"
    var components = URLComponents()
    components.scheme = "https"
    components.host = "www.youtube.com"
    components.path = "/oembed"
    components.queryItems = [
      URLQueryItem(name: "url", value: canonicalWatch),
      URLQueryItem(name: "format", value: "json"),
    ]
    return components.url
  }

  private static func extractVideoId(from urlString: String) -> String? {
    guard let url = URL(string: urlString) else { return nil }
    let host = (url.host ?? "").lowercased()
    let path = url.path

    // 1) 典型 watch?v=ID
    if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
      let v = items.first(where: { $0.name == "v" })?.value, !v.isEmpty
    {
      return v
    }

    // 2) 路径形式: /embed/ID, /v/ID, /shorts/ID
    let parts = path.split(separator: "/").map(String.init)
    if parts.count >= 2 {
      let prefix = parts[0]
      let candidate = parts[1]
      if prefix == "embed" || prefix == "v" || prefix == "shorts" {
        return candidate
      }
    }

    // 3) youtu.be/ID（若未来扩展支持 youtu.be，这里直接命中）
    if host == "youtu.be", let id = path.split(separator: "/").first.map(String.init), !id.isEmpty {
      return id
    }

    return nil
  }

  private static func makeDefaultRequest(url: URL) -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
    request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
    request.setValue(
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 "
        + "(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
      forHTTPHeaderField: "User-Agent"
    )
    request.timeoutInterval = 10
    return request
  }

  private static func makeImageRequest(url: URL) -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    request.setValue(
      "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
      forHTTPHeaderField: "Accept"
    )
    request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
    request.setValue(
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 "
        + "(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
      forHTTPHeaderField: "User-Agent"
    )
    request.timeoutInterval = 10
    return request
  }

  private struct OEmbedResponse: Decodable {
    let title: String?
    let thumbnailUrl: String?
    let providerUrl: String?
  }
}
