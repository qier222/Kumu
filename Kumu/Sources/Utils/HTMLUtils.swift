import Logging
import SwiftSoup

struct HTMLUtils {
  static let logger = Logger(label: Constants.loggerLabel("html-utils"))

  static func getTitle(_ doc: Document) -> String? {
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

  static func getMetaImage(_ doc: Document) -> String? {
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

  static func getFavicon(_ doc: Document) -> String? {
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
