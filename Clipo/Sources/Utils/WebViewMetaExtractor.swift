import AppKit
import Foundation
import Logging
import WebKit

struct WebViewMetaExtractor {
  static let logger = Logger(label: "com.getclipo.webview-meta-extractor")

  // 专为导航等待的代理（WKNavigationDelegate 必须为 class）
  final class NavigationWaiter: NSObject, WKNavigationDelegate {
    var onFinish: ((Bool) -> Void)?
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
      WebViewMetaExtractor.logger.info("✅ WebView didFinish")
      onFinish?(true)
    }
    func webView(
      _ webView: WKWebView,
      didFail navigation: WKNavigation!,
      withError error: Error
    ) {
      WebViewMetaExtractor.logger.error("❌ WebView didFail: \(error.localizedDescription)")
      onFinish?(false)
    }
    func webView(
      _ webView: WKWebView,
      didFailProvisionalNavigation navigation: WKNavigation!,
      withError error: Error
    ) {
      WebViewMetaExtractor.logger.error(
        "❌ WebView didFailProvisional: \(error.localizedDescription)")
      onFinish?(false)
    }
  }

  // 入口 API（保持与 HtmlUtils 同步）
  @MainActor
  static func getWebpageMetaFromWebView(url: String, timeout: TimeInterval = 10.0) async
    -> WebpageMeta?
  {
    logger.info("🌐 使用 WebView 获取meta信息: \(url)")
    guard let originalURL = URL(string: url) else {
      logger.error("❌ Invalid URL for WebView: \(url)")
      return nil
    }

    // 统一准备上下文（如遇到 X.com 则改写并注入 headers）
    let xRules = xComAdaptation(for: originalURL)
    let effectiveURL = xRules?.effectiveURL ?? originalURL
    let webView = makeWebView(userAgent: xRules?.headers["User-Agent"])
    let request = makeRequest(for: effectiveURL, headers: xRules?.headers)

    let didFinish = await load(webView: webView, request: request, timeout: timeout)
    logger.info(
      didFinish
        ? "🌐 WebView 加载完成: \(effectiveURL.absoluteString)"
        : "🌐 WebView 未完全加载，尝试提取: \(effectiveURL.absoluteString)"
    )

    // 调试：抓取页面 HTML
    let html = await evaluateString(webView, js: "document.documentElement.outerHTML.toString()")
    logger.info("🧾 网页内容: \(html ?? "空")")
    #if DEBUG
      if let html = html, !html.isEmpty {
        debugSaveHTML(for: effectiveURL, html: html)
      }
    #endif

    // 元信息抽取
    let meta = await extractMeta(webView: webView)

    // favicon 兜底：/favicon.ico
    let faviconURLString: String? = {
      if let favicon = meta.faviconUrlString, !favicon.isEmpty {
        return favicon
      }
      if let scheme = effectiveURL.scheme, let host = effectiveURL.host {
        return "\(scheme)://\(host)/favicon.ico"
      }
      return nil
    }()

    // 下载图片
    var imageData: Data?
    if let imageUrlString = meta.imageUrlString {
      imageData = await HtmlUtils.fetchImage(imageUrlString, baseURL: effectiveURL.absoluteString)
    }

    var faviconData: Data?
    if let faviconURLString = faviconURLString {
      faviconData = await HtmlUtils.fetchImage(
        faviconURLString, baseURL: effectiveURL.absoluteString)
    }

    return WebpageMeta(title: meta.title, image: imageData, favicon: faviconData)
  }

  // MARK: - Helpers

  // 将 X.com 相关逻辑集中于此：改写为 twitter.com，并提供所需 Headers
  private static func xComAdaptation(for url: URL) -> (
    effectiveURL: URL, headers: [String: String]
  )? {
    let host = url.host?.lowercased() ?? ""
    guard host == "x.com" || host == "www.x.com" else { return nil }
    guard var comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
    comps.host = "twitter.com"
    guard let newURL = comps.url else { return nil }
    logger.info("🔁 x.com 已改写为 twitter.com: \(newURL.absoluteString)")
    let headers: [String: String] = [
      "Host": "twitter.com",
      "Sec-Fetch-Site": "none",
      "Connection": "keep-alive",
      "Sec-Fetch-Mode": "navigate",
      "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
      "User-Agent":
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_11_1) AppleWebKit/601.2.4 (KHTML, like Gecko) Version/9.0.1 Safari/601.2.4 facebookexternalhit/1.1 Facebot Twitterbot/1.0",
      "Accept-Language": "en-US,en;q=0.9",
      "Sec-Fetch-Dest": "document",
      "Accept-Encoding": "gzip, deflate, br",
    ]
    return (newURL, headers)
  }

  @MainActor
  private static func makeWebView(userAgent: String?) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.defaultWebpagePreferences.allowsContentJavaScript = true
    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.customUserAgent =
      userAgent
      ?? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
    return webView
  }

  private static func makeRequest(for url: URL, headers: [String: String]?) -> URLRequest {
    var request = URLRequest(url: url)
    headers?.forEach { key, value in
      request.setValue(value, forHTTPHeaderField: key)
    }
    return request
  }

  @MainActor
  private static func load(webView: WKWebView, request: URLRequest, timeout: TimeInterval)
    async -> Bool
  {
    let waiter = NavigationWaiter()
    webView.navigationDelegate = waiter
    _ = webView.load(request)

    return await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
      var resumed = false
      waiter.onFinish = { success in
        if !resumed {
          resumed = true
          continuation.resume(returning: success)
        }
      }
      DispatchQueue.main.asyncAfter(deadline: .now() + timeout) {
        if !resumed {
          logger.warning("⏰ WebView 加载超时: \(request.url?.absoluteString ?? "unknown")")
          resumed = true
          continuation.resume(returning: false)
        }
      }
    }
  }

  @MainActor
  private static func evaluateString(_ webView: WKWebView, js: String) async -> String? {
    await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
      webView.evaluateJavaScript(js) { result, error in
        if let error = error {
          logger.debug("🧪 JS 执行失败: \(error.localizedDescription)")
          continuation.resume(returning: nil)
          return
        }
        if let str = result as? String, !str.isEmpty {
          continuation.resume(returning: str)
          return
        }
        continuation.resume(returning: nil)
      }
    }
  }

  @MainActor
  private static func extractMeta(webView: WKWebView) async -> (
    title: String?, imageUrlString: String?, faviconUrlString: String?
  ) {
    let extractMetaJS = """
      (function(){
        function getAttr(selector, attr){
          var el = document.querySelector(selector);
          return el ? (el.getAttribute(attr) || '') : '';
        }
        function firstNonEmpty(arr){
          for (var i=0; i<arr.length; i++){ if (arr[i] && arr[i].trim() !== '') return arr[i]; }
          return '';
        }
        var title = firstNonEmpty([
          getAttr('meta[property="og:title"]','content'),
          getAttr('meta[name="og:title"]','content'),
          getAttr('meta[name="title"]','content'),
          document.title || ''
        ]);
        var image = firstNonEmpty([
          getAttr('meta[property="og:image"]','content'),
          getAttr('meta[name="og:image"]','content'),
          getAttr('meta[property="og:image:secure_url"]','content'),
          getAttr('meta[name="twitter:image"]','content'),
          getAttr('meta[name="twitter:image:src"]','content'),
          getAttr('meta[itemprop="image"]','content')
        ]);
        var favicon = '';
        var rels = ['icon','shortcut icon','apple-touch-icon','apple-touch-icon-precomposed','mask-icon'];
        for (var i=0; i<rels.length; i++){
          var link = document.querySelector('link[rel="'+rels[i]+'"]');
          if (link) { favicon = link.getAttribute('href') || ''; if (favicon) break; }
        }
        if (!favicon){
          var anyIcon = document.querySelector('link[rel*="icon"]');
          if (anyIcon) favicon = anyIcon.getAttribute('href') || '';
        }
        return JSON.stringify({ title: title || '', image: image || '', favicon: favicon || '' });
      })();
      """

    if let jsonString = await evaluateString(webView, js: extractMetaJS),
      let jsonData = jsonString.data(using: .utf8)
    {
      struct Extracted: Decodable {
        let title: String
        let image: String
        let favicon: String
      }
      if let meta = try? JSONDecoder().decode(Extracted.self, from: jsonData) {
        let title = meta.title.isEmpty ? nil : meta.title
        let imageUrlString = meta.image.isEmpty ? nil : meta.image
        let faviconUrlString = meta.favicon.isEmpty ? nil : meta.favicon
        return (title, imageUrlString, faviconUrlString)
      }
    }
    return (nil, nil, nil)
  }

  #if DEBUG
    private static func debugSaveHTML(for url: URL, html: String) {
      let fileManager = FileManager.default
      guard
        let downloadsURL = fileManager.urls(
          for: .downloadsDirectory, in: .userDomainMask
        ).first
      else {
        logger.error("❌ 无法定位下载目录")
        return
      }
      let debugDir = downloadsURL.appendingPathComponent("Clipo_Debug", isDirectory: true)
      do {
        try fileManager.createDirectory(
          at: debugDir, withIntermediateDirectories: true, attributes: nil)
      } catch {
        logger.error("❌ 创建调试目录失败: \(error.localizedDescription)")
        return
      }
      let formatter = DateFormatter()
      formatter.dateFormat = "yyyyMMdd_HHmmss"
      let timestamp = formatter.string(from: Date())
      let host = (url.host ?? "page")
      let rawName = "\(host)_\(timestamp)"
      let safeName = rawName.replacingOccurrences(
        of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
      let fileURL = debugDir.appendingPathComponent("\(safeName).html")
      do {
        try html.data(using: .utf8)?.write(to: fileURL, options: .atomic)
        logger.info("💾 HTML 已保存: \(fileURL.path)")
      } catch {
        logger.error("❌ 写入 HTML 失败: \(error.localizedDescription)")
      }
    }
  #endif
}
