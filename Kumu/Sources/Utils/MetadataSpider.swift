import AppKit
import Foundation
import Logging
import SwiftSoup

struct WebpageMetadata {
  var title: String?
  var image: Data?
  var imageUrl: String?
  var imageHeight: Int?
  var imageWidth: Int?
  var favicon: Data?
  var faviconUrl: String?

  var hasPresentationMetadata: Bool {
    title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
      || image?.isEmpty == false
      || favicon?.isEmpty == false
  }

  var hasMetadataSufficientToSkipWebView: Bool {
    title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
      || image?.isEmpty == false
  }

  func fillingMissingValues(from fallback: WebpageMetadata?) -> WebpageMetadata {
    guard let fallback else { return self }
    return WebpageMetadata(
      title: title ?? fallback.title,
      image: image ?? fallback.image,
      imageUrl: imageUrl ?? fallback.imageUrl,
      imageHeight: imageHeight ?? fallback.imageHeight,
      imageWidth: imageWidth ?? fallback.imageWidth,
      favicon: favicon ?? fallback.favicon,
      faviconUrl: faviconUrl ?? fallback.faviconUrl
    )
  }
}

struct MetadataSpider {
  static let logger = Logger(label: Constants.loggerLabel("metadata-spider"))

  static func getWebpageMetaViaURLSession(url: String) async -> WebpageMetadata? {
    let interval = MainWindowPerformanceSignposts.signposter.beginInterval("URL Metadata Fetch")
    defer {
      MainWindowPerformanceSignposts.signposter.endInterval("URL Metadata Fetch", interval)
    }

    logger.info("🌐 开始获取网页元数据: \(url)")

    guard let pageURL = URL(string: url) else {
      logger.error("❌ 无法解析链接 URL: \(url)")
      return nil
    }

    let document = await Request.fetchHTML(url)

    guard let document: Document = document else {
      return nil
    }

    var faviconDocument = document
    var title = HTMLUtils.getTitle(document)
    var imageUrl = HTMLUtils.getMetaImage(document)

    if TwitterSpiderBoy.isTwitterURL(url) {
      let twitterDocument = await TwitterSpiderBoy.getDocument(url: url)
      if let twitterDocument = twitterDocument {
        faviconDocument = twitterDocument
        title = HTMLUtils.getTitle(twitterDocument)
        imageUrl = HTMLUtils.getMetaImage(twitterDocument)
      }
    }

    if YouTubeSpiderBoy.isYouTubeURL(url) {
      if YouTubeSpiderBoy.isContainVideoId(url: url) {
        let youtubeMetadata = await YouTubeSpiderBoy.getYoutubeVideoMetadata(url: url)
        guard youtubeMetadata?.hasPresentationMetadata == true else {
          return nil
        }
        return youtubeMetadata
      } else {
        return nil  // 交给 webview 去处理
      }
    }

    let resolvedImageURL = imageUrl.map { modifyImageURL($0) }
    async let imageTask: Data? = {
      guard let resolvedImageURL else { return nil }
      return await Request.fetchImage(resolvedImageURL, baseURL: url)
    }()
    async let faviconTask: Data? = LinkFaviconFinder.fetchFaviconData(
      url: pageURL,
      prefetchedHTML: faviconDocument
    )

    let (image, favicon) = await (imageTask, faviconTask)

    let metadata = WebpageMetadata(title: title, image: image, favicon: favicon)
    guard metadata.hasPresentationMetadata else {
      MainWindowPerformanceSignposts.signposter.emitEvent("URL Metadata Empty")
      return nil
    }
    return metadata
  }

  static func shouldUseURLSession(_ url: String) -> Bool {
    guard let url = URL(string: url) else { return false }
    return url.scheme == "http" || url.scheme == "https"
  }

  static func modifyImageURL(_ url: String) -> String {
    let url = BilibiliSpiderBoy.modifyImageURL(url)
    return url
  }
}
