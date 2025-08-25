import Foundation
import Logging
import SwiftSoup

struct TwitterSpiderBoy {
  static let logger = Logger(label: "com.getclipo.twitter-spider-boy")
  static func getDocument(url: String) -> Document? {
    guard let effectiveURL = rewriteXDotComIfNeeded(url) else { return nil }
    let request = makeTwitterLikeRequest(url: effectiveURL)
    guard let data = syncFetch(request: request) else { return nil }
    guard let html = decodeHTMLData(data) else { return nil }
    return try? SwiftSoup.parse(html)
  }

  static func isTwitterURL(_ url: String) -> Bool {
    let effectiveURL = URL(string: url)
    guard let host = effectiveURL?.host?.lowercased() else { return false }
    return host == "twitter.com" || host == "www.twitter.com" || host == "x.com"
      || host == "www.x.com"
  }

  // MARK: - Helpers
  private static func rewriteXDotComIfNeeded(_ urlString: String) -> URL? {
    guard var components = URLComponents(string: urlString) else {
      logger.error("❌ 无效 URL: \(urlString)")
      return nil
    }
    let hostLowercased = (components.host ?? "").lowercased()
    if hostLowercased == "x.com" || hostLowercased == "www.x.com" {
      components.host = "twitter.com"
      if let s = components.string { logger.info("🔁 x.com 已改写为 twitter.com: \(s)") }
    }
    guard let url = components.url else {
      logger.error("❌ URL 组装失败: \(urlString)")
      return nil
    }
    return url
  }

  private static func makeTwitterLikeRequest(url: URL) -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    request.setValue("twitter.com", forHTTPHeaderField: "Host")
    request.setValue("none", forHTTPHeaderField: "Sec-Fetch-Site")
    request.setValue("keep-alive", forHTTPHeaderField: "Connection")
    request.setValue("navigate", forHTTPHeaderField: "Sec-Fetch-Mode")
    request.setValue(
      "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
      forHTTPHeaderField: "Accept"
    )
    request.setValue(
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_11_1) AppleWebKit/601.2.4 (KHTML, like Gecko) "
        + "Version/9.0.1 Safari/601.2.4 facebookexternalhit/1.1 Facebot Twitterbot/1.0",
      forHTTPHeaderField: "User-Agent"
    )
    request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
    request.setValue("document", forHTTPHeaderField: "Sec-Fetch-Dest")
    request.setValue("gzip, deflate, br", forHTTPHeaderField: "Accept-Encoding")
    request.timeoutInterval = 10
    return request
  }

  private static func syncFetch(request: URLRequest) -> Data? {
    logger.info("🌐 请求 Twitter 页面: \(request.url?.absoluteString ?? "")")
    var receivedData: Data?
    var receivedError: Error?
    let semaphore = DispatchSemaphore(value: 0)
    let task = URLSession.shared.dataTask(with: request) { data, _, error in
      receivedData = data
      receivedError = error
      semaphore.signal()
    }
    task.resume()
    let waitResult = semaphore.wait(timeout: .now() + 12)
    if waitResult == .timedOut {
      logger.warning("⏰ 请求超时: \(request.url?.absoluteString ?? "")")
      task.cancel()
      return nil
    }
    if let error = receivedError {
      logger.error("❌ 请求失败: \(error.localizedDescription)")
      return nil
    }
    guard let data = receivedData else {
      logger.error("❌ 未收到数据")
      return nil
    }
    return data
  }

  private static func decodeHTMLData(_ data: Data) -> String? {
    if let html = String(data: data, encoding: .utf8) { return html }
    if let html = String(data: data, encoding: .isoLatin1) { return html }
    logger.warning("⚠️ HTML 解码失败")
    return nil
  }
}
