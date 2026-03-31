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

    let document = await Request.fetchHTML(url)

    guard let document: Document = document else {
      return nil
    }

    var title = HTMLUtils.getTitle(document)
    var imageUrl = HTMLUtils.getMetaImage(document)
    var faviconUrl = HTMLUtils.getFavicon(document)

    if TwitterSpiderBoy.isTwitterURL(url) {
      let twitterDocument = await TwitterSpiderBoy.getDocument(url: url)
      if let twitterDocument = twitterDocument {
        title = HTMLUtils.getTitle(twitterDocument)
        imageUrl = HTMLUtils.getMetaImage(twitterDocument)
        faviconUrl = HTMLUtils.getFavicon(twitterDocument)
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
    var favicon: Data? = nil
    if let faviconUrl = faviconUrl {
      favicon = await Request.fetchImage(faviconUrl, baseURL: url)
    }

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
    var url = BilibiliSpiderBoy.modifyImageURL(url)
    return url
  }
}
