import Foundation
import Logging

struct BilibiliSpiderBoy {
  static let logger = Logger(label: Constants.loggerLabel("bilibili-spider-boy"))

  static func isBilibiliURL(_ urlString: String) -> Bool {
    guard let url = URL(string: urlString) else {
      return false
    }

    if url.host != "www.bilibili.com" && url.host != "bilibili.com" && url.host != "b23.tv" {
      return false
    }

    return true
  }

  static func modifyImageURL(_ url: String) -> String {
    if url.contains(".hdslb.com") {
      return url.replacingOccurrences(of: "@100w_100h_1c.png", with: "")
    }

    return url
  }
}
