import AppKit
import Foundation
import Logging
import SwiftSoup
import WebKit

struct MetadataSpiderWebView {
  static let logger = Logger(label: Constants.loggerLabel("webview-meta-extractor"))

  static func getWebpageMetaViaWebview(url: String, timeout: TimeInterval = 10.0) async
    -> WebpageMetadata?
  {
    logger.info("🌐 使用 WebView 获取meta信息: \(url)")
    guard let originalURL = URL(string: url) else {
      logger.error("❌ Invalid URL for WebView: \(url)")
      return nil
    }

    // 统一准备上下文
    let effectiveURL = originalURL

    // 如果目标是图片资源，直接下载并返回，避免启动 WebView
    if let contentType = await headContentType(for: effectiveURL), contentType.hasPrefix("image/") {
      logger.info("🖼️ 检测到图片资源，直接返回: \(contentType)")
      let data = await Request.fetchImage(effectiveURL.absoluteString)
      return WebpageMetadata(
        title: nil,
        image: data,
        imageUrl: effectiveURL.absoluteString,
        favicon: nil,
        faviconUrl: nil
      )
    }

    // 在主线程上创建并驱动 WKWebView（通过 @MainActor 辅助方法自动切换）
    let webView = await makeWebView(userAgent: nil)
    let request = makeRequest(for: effectiveURL, headers: nil)

    let didFinish = await load(webView: webView, request: request, timeout: timeout)
    logger.info(
      didFinish
        ? "🌐 WebView 加载完成: \(effectiveURL.absoluteString)"
        : "🌐 WebView 未完全加载，尝试提取: \(effectiveURL.absoluteString)"
    )

    // 加载完成后，等待 1 秒再进行抓取，给动态内容留出渲染时间
    // if didFinish {
    //   logger.info("⏳ 页面已完成加载，等待 1 秒后再抓取")
    //   try? await Task.sleep(nanoseconds: 1_000_000_000)
    // }

    let document = await extractDocument(webView: webView, baseURL: effectiveURL)

    // 调试：抓取页面 HTML
    #if DEBUG
      if let html = await evaluateString(
        webView, js: "document.documentElement.outerHTML.toString()"),
        !html.isEmpty
      {
        debugSaveHTML(for: effectiveURL, html: html)
      }
    #endif

    // 元信息抽取
    let meta = await extractMeta(webView: webView)

    // 并发下载图片与 favicon
    var imageTask: Task<Data?, Never>?
    if let imageUrlString = meta.imageUrlString {
      let base = effectiveURL.absoluteString
      imageTask = Task { await Request.fetchImage(imageUrlString, baseURL: base) }
    }

    let faviconTask = Task<Data?, Never> {
      if let document {
        return await LinkFaviconFinder.fetchFaviconData(
          url: effectiveURL,
          prefetchedHTML: document
        )
      }

      let faviconURLString: String? = {
        if let favicon = meta.faviconUrlString, !favicon.isEmpty {
          return favicon
        }
        if let scheme = effectiveURL.scheme, let host = effectiveURL.host {
          return "\(scheme)://\(host)/favicon.ico"
        }
        return nil
      }()

      guard let faviconURLString else {
        return nil
      }

      return await Request.fetchImage(faviconURLString, baseURL: effectiveURL.absoluteString)
    }

    let imageData = await imageTask?.value
    let faviconData = await faviconTask.value

    // 调试：保存 image 和 favicon 文件
    #if DEBUG
      debugSaveImages(for: effectiveURL, imageData: imageData, faviconData: faviconData)
    #endif

    return WebpageMetadata(
      title: meta.title,
      image: imageData,
      imageUrl: meta.imageUrlString,
      favicon: faviconData,
      faviconUrl: nil,
    )
  }

  @MainActor
  private static func contentRuleList() async -> WKContentRuleList? {
    let rules = """
      [
        {
          "trigger": { "url-filter": ".*", "resource-type": ["image", "media", "font"] },
          "action": { "type": "block" }
        }
      ]
      """
    return await withCheckedContinuation { (c: CheckedContinuation<WKContentRuleList?, Never>) in
      WKContentRuleListStore.default().compileContentRuleList(
        forIdentifier: "\(Constants.bundleIdentifier).meta.block.v1",
        encodedContentRuleList: rules
      ) { ruleList, error in
        if let error = error {
          logger.warning("🧱 内容拦截器编译失败: \(error.localizedDescription)")
          c.resume(returning: nil)
          return
        }
        if ruleList != nil { logger.info("🧱 已启用内容拦截器（屏蔽图片/媒体/字体）") }
        c.resume(returning: ruleList)
      }
    }
  }

  // 元信息提取脚本（独立常量，避免函数过长）
  private static let metaScript: String = """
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

  private struct ExtractedMeta {
    let title: String?
    let imageUrlString: String?
    let faviconUrlString: String?
  }

  // 专为导航等待的代理（WKNavigationDelegate 必须为 class）
  final class NavigationWaiter: NSObject, WKNavigationDelegate {
    var onFinish: ((Bool) -> Void)?
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
      MetadataSpiderWebView.logger.info("✅ WebView didFinish")
      onFinish?(true)
    }
    func webView(
      _ webView: WKWebView,
      didFail navigation: WKNavigation!,
      withError error: Error
    ) {
      MetadataSpiderWebView.logger.error("❌ WebView didFail: \(error.localizedDescription)")
      onFinish?(false)
    }
    func webView(
      _ webView: WKWebView,
      didFailProvisionalNavigation navigation: WKNavigation!,
      withError error: Error
    ) {
      MetadataSpiderWebView.logger.error(
        "❌ WebView didFailProvisional: \(error.localizedDescription)")
      onFinish?(false)
    }
  }

  // MARK: - Helpers

  @MainActor
  private static func makeWebView(userAgent: String?) async -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .nonPersistent()
    configuration.defaultWebpagePreferences.allowsContentJavaScript = true
    if let ruleList = await contentRuleList() {
      configuration.userContentController.add(ruleList)
    }
    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.customUserAgent =
      userAgent
      ?? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 "
      + "(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"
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
  private static func load(webView: WKWebView, request: URLRequest, timeout: TimeInterval) async
    -> Bool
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
  private static func extractDocument(webView: WKWebView, baseURL: URL) async -> Document? {
    guard
      let html = await evaluateString(webView, js: "document.documentElement.outerHTML.toString()"),
      !html.isEmpty
    else {
      return nil
    }

    return try? SwiftSoup.parse(html, baseURL.absoluteString)
  }

  @MainActor
  private static func extractMeta(webView: WKWebView) async -> ExtractedMeta {
    if let jsonString = await evaluateString(webView, js: metaScript),
      let jsonData = jsonString.data(using: .utf8)
    {
      struct Extracted: Decodable {
        let title: String
        let image: String
        let favicon: String
      }
      if let meta = try? JSONDecoder().decode(Extracted.self, from: jsonData) {
        let title = meta.title.isEmpty ? nil : meta.title
        let imageUrlString = meta.image.isEmpty ? nil : MetadataSpider.modifyImageURL(meta.image)
        let faviconUrlString = meta.favicon.isEmpty ? nil : meta.favicon
        return ExtractedMeta(
          title: title, imageUrlString: imageUrlString, faviconUrlString: faviconUrlString)
      }
    }
    return ExtractedMeta(title: nil, imageUrlString: nil, faviconUrlString: nil)
  }

  /// 通过 HEAD 请求获取 Content-Type（若失败则返回 nil）
  private static func headContentType(for url: URL) async -> String? {
    var request = URLRequest(url: url)
    request.httpMethod = "HEAD"
    request.timeoutInterval = 8
    do {
      let (_, response) = try await URLSession.shared.data(for: request)
      if let http = response as? HTTPURLResponse {
        if let mime = http.mimeType, !mime.isEmpty { return mime }
        if let contentType = http.allHeaderFields["Content-Type"] as? String, !contentType.isEmpty {
          return contentType
        }
      }
    } catch {
      logger.debug("🧪 HEAD 请求失败，跳过类型预检: \(error.localizedDescription)")
    }
    return nil
  }

  #if DEBUG
    private static func debugSaveFile(for url: URL, data: Data, fileExtension: String, type: String)
    {
      let fileManager = FileManager.default
      guard
        let downloadsURL = fileManager.urls(
          for: .downloadsDirectory, in: .userDomainMask
        ).first
      else {
        logger.error("❌ 无法定位下载目录")
        return
      }
      let debugDir = downloadsURL.appendingPathComponent("\(Constants.appName)_Debug", isDirectory: true)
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
      let fileURL = debugDir.appendingPathComponent("\(safeName).\(fileExtension)")
      do {
        try data.write(to: fileURL, options: .atomic)
        logger.info("💾 \(type) 已保存: \(fileURL.path)")
      } catch {
        logger.error("❌ 写入 \(type) 失败: \(error.localizedDescription)")
      }
    }

    private static func debugSaveHTML(for url: URL, html: String) {
      guard let data = html.data(using: .utf8) else {
        logger.error("❌ 无法转换 HTML 为 Data")
        return
      }
      debugSaveFile(for: url, data: data, fileExtension: "html", type: "HTML")
    }

    private static func debugSaveImages(for url: URL, imageData: Data?, faviconData: Data?) {
      if let imageData = imageData {
        let imageExtension: String
        if imageData.starts(with: [0xFF, 0xD8, 0xFF]) {
          imageExtension = "jpg"
        } else if imageData.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
          imageExtension = "png"
        } else if imageData.starts(with: [0x47, 0x49, 0x46]) {
          imageExtension = "gif"
        } else if imageData.starts(with: [0x52, 0x49, 0x46, 0x46]) && imageData.count > 12
          && imageData[8...11] == Data([0x57, 0x45, 0x42, 0x50])
        {
          imageExtension = "webp"
        } else {
          imageExtension = "bin"
        }
        debugSaveFile(
          for: url, data: imageData, fileExtension: "image.\(imageExtension)", type: "图片")
      }

      if let faviconData = faviconData {
        let faviconExtension: String
        if faviconData.starts(with: [0xFF, 0xD8, 0xFF]) {
          faviconExtension = "jpg"
        } else if faviconData.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
          faviconExtension = "png"
        } else if faviconData.starts(with: [0x47, 0x49, 0x46]) {
          faviconExtension = "gif"
        } else if faviconData.starts(with: [0x00, 0x00, 0x01, 0x00]) {
          faviconExtension = "ico"
        } else if faviconData.starts(with: [0x52, 0x49, 0x46, 0x46]) && faviconData.count > 12
          && faviconData[8...11] == Data([0x57, 0x45, 0x42, 0x50])
        {
          faviconExtension = "webp"
        } else {
          faviconExtension = "bin"
        }
        debugSaveFile(
          for: url, data: faviconData, fileExtension: "favicon.\(faviconExtension)", type: "图标")
      }
    }
  #endif
}
