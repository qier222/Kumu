import Foundation
import Logging
import SwiftSoup

struct Request {
  static let logger = Logger(label: Constants.loggerLabel("request"))

  /// 将相对 URL 转换为绝对 URL
  /// - Parameters:
  ///   - urlString: 待转换的 URL 字符串，可以是绝对 URL、相对路径或协议相对 URL
  ///   - baseURL: 基础 URL，用于解析相对路径
  /// - Returns: 绝对 URL 字符串
  private static func resolveAbsoluteURL(_ urlString: String, baseURL: String? = nil) -> String {
    // 处理协议相对 URL (以 // 开头)
    if urlString.hasPrefix("//") {
      // 从 baseURL 获取协议，如果没有则默认使用 https
      if let baseURL = baseURL,
        let url = URL(string: baseURL),
        let scheme = url.scheme
      {
        return "\(scheme):\(urlString)"
      } else {
        return "https:\(urlString)"
      }
    }

    // 如果已经是绝对 URL，直接返回
    if urlString.hasPrefix("http") {
      return urlString
    }

    // 处理相对路径
    guard let baseURL = baseURL else {
      return urlString
    }

    if urlString.hasPrefix("/") {
      // 绝对路径，只需要域名
      if let url = URL(string: baseURL), let scheme = url.scheme, let host = url.host {
        return "\(scheme)://\(host)\(urlString)"
      } else {
        return urlString
      }
    } else {
      // 相对路径，需要完整路径
      if let baseURLObj = URL(string: baseURL) {
        return baseURLObj.appendingPathComponent(urlString).absoluteString
      } else {
        return urlString
      }
    }
  }

  static func fetchHTML(_ urlString: String) async -> Document? {
    let maximumHTMLSize = 2 * 1024 * 1024
    guard let url = URL(string: urlString) else {
      logger.error("❌ Invalid URL: \(urlString)")
      return nil
    }

    do {
      let request = URLRequest(
        url: url,
        cachePolicy: .useProtocolCachePolicy,
        timeoutInterval: 10
      )
      let (data, response) = try await URLSession.shared.data(for: request)
      guard data.count <= maximumHTMLSize else {
        logger.warning("⚠️ HTML response exceeds 2 MB limit: \(urlString)")
        return nil
      }
      guard let html = String(data: data, encoding: .utf8) else {
        logger.warning("⚠️ Failed to decode HTML as UTF-8 for URL: \(urlString)")
        return nil
      }

      let baseURL = response.url?.absoluteString ?? urlString
      return try? SwiftSoup.parse(html, baseURL)
    } catch {
      logger.error("🌐 Failed to fetch HTML: \(error.localizedDescription)")
      return nil
    }
  }

  static func fetchImage(_ urlString: String, baseURL: String? = nil) async -> Data? {
    let maximumImageSize = 20 * 1024 * 1024
    // 如果传入的是 http://，升级为 https://
    var normalizedURLString = urlString
    if normalizedURLString.hasPrefix("http://") {
      normalizedURLString = "https://" + normalizedURLString.dropFirst(7)
      logger.info("🔐 Upgraded URL scheme to HTTPS for image request")
    }

    let absoluteURLString = resolveAbsoluteURL(normalizedURLString, baseURL: baseURL)

    guard let url = URL(string: absoluteURLString) else {
      logger.error("❌ Invalid image URL: \(absoluteURLString)")
      return nil
    }

    logger.info("🌐 Fetching image: \(url.absoluteString)")

    let request = URLRequest(
      url: url,
      cachePolicy: .useProtocolCachePolicy,
      timeoutInterval: 10
    )

    do {
      let (data, response) = try await URLSession.shared.data(for: request)
      if let httpResponse = response as? HTTPURLResponse,
        !(200..<300).contains(httpResponse.statusCode)
      {
        logger.warning(
          "⚠️ Image request returned HTTP \(httpResponse.statusCode): \(url.absoluteString)")
        return nil
      }
      guard !data.isEmpty, data.count <= maximumImageSize else {
        logger.warning(
          "⚠️ Image data size invalid (\(data.count) bytes): \(url.absoluteString)")
        return nil
      }
      logger.info("🌐 Image data: \(data.count) bytes \(url.absoluteString)")

      // 检查是否为 ICO 格式，如果是则转换为 PNG
      if IcoImageUtils.isICOFormat(data) {
        logger.info("🔄 Converting ICO favicon to PNG format")
        if let pngData = IcoImageUtils.convertICOToPNG(data) {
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

  static func fetch(request: URLRequest, timeout: TimeInterval = 12) async -> Data? {
    logger.info("🌐 请求: \(request.url?.absoluteString ?? "")")

    var effectiveRequest = request
    effectiveRequest.timeoutInterval = timeout

    do {
      let (data, _) = try await URLSession.shared.data(for: effectiveRequest)
      return data
    } catch {
      logger.error("❌ 请求失败: \(error.localizedDescription)")
      return nil
    }
  }
}
