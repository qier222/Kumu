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
}

struct MetadataSpider {
  static let logger = Logger(label: Constants.loggerLabel("metadata-spider"))

  static func getWebpageMetaViaURLSession(url: String) async -> WebpageMetadata? {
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
        return youtubeMetadata
      } else {
        return nil  // 交给 webview 去处理
      }
    }

    var image: Data? = nil
    if let imageUrl = imageUrl {
      let modifiedImageURL = modifyImageURL(imageUrl)
      image = await Request.fetchImage(modifiedImageURL, baseURL: url)
    }

    let favicon = await LinkFaviconFinder.fetchFaviconData(
      url: pageURL,
      prefetchedHTML: faviconDocument
    )

    return WebpageMetadata(title: title, image: image, favicon: favicon)
  }

  static func shouldUseURLSession(_ url: String) -> Bool {
    if TwitterSpiderBoy.isTwitterURL(url) {
      return true
    }
    if YouTubeSpiderBoy.isYouTubeURL(url) && YouTubeSpiderBoy.isContainVideoId(url: url) {
      return true
    }
    return false
  }

  static func modifyImageURL(_ url: String) -> String {
    let url = BilibiliSpiderBoy.modifyImageURL(url)
    return url
  }
}
