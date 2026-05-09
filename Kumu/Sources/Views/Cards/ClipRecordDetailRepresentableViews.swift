import AVKit
import AppKit
import SwiftUI
import WebKit

// MARK: - AppKit 与 WebKit 包装

struct ClipRecordDetailPlainTextView: NSViewRepresentable {
  @Environment(\.colorScheme) private var colorScheme

  let text: String
  let isPlaceholder: Bool
  let isMonospaced: Bool

  func makeNSView(context: Context) -> NSScrollView {
    let scrollView = NSScrollView()
    scrollView.drawsBackground = false
    scrollView.borderType = .noBorder
    scrollView.hasVerticalScroller = true
    scrollView.autohidesScrollers = true

    let textView = NSTextView()
    textView.isEditable = false
    textView.isSelectable = true
    textView.drawsBackground = false
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.autoresizingMask = [.width]
    textView.textContainerInset = NSSize(width: 14, height: 14)
    textView.textContainer?.lineFragmentPadding = 0
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.heightTracksTextView = false
    textView.textContainer?.containerSize = NSSize(
      width: scrollView.contentSize.width,
      height: CGFloat.greatestFiniteMagnitude
    )

    scrollView.documentView = textView
    return scrollView
  }

  func updateNSView(_ scrollView: NSScrollView, context: Context) {
    guard let textView = scrollView.documentView as? NSTextView else {
      return
    }

    textView.string = text
    textView.font = ClipRecordDetailPlainTextFontResolver.font(isMonospaced: isMonospaced)
    textView.textColor = isPlaceholder ? .placeholderTextColor : primaryTextColor
    textView.backgroundColor = .clear
    textView.textContainer?.containerSize = NSSize(
      width: scrollView.contentSize.width,
      height: CGFloat.greatestFiniteMagnitude
    )
  }

  private var primaryTextColor: NSColor {
    colorScheme == .dark ? .white : .black
  }
}

enum ClipRecordDetailPlainTextFontResolver {
  static func font(isMonospaced: Bool) -> NSFont {
    isMonospaced
      ? NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
      : NSFont.systemFont(ofSize: 14)
  }
}

struct ClipRecordDetailURLWebView: NSViewRepresentable {
  let url: URL

  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  func makeNSView(context: Context) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.allowsMagnification = true
    webView.setValue(false, forKey: "drawsBackground")
    return webView
  }

  func updateNSView(_ webView: WKWebView, context: Context) {
    guard context.coordinator.loadedURL != url else {
      return
    }

    context.coordinator.loadedURL = url
    webView.load(URLRequest(url: url))
  }

  final class Coordinator {
    var loadedURL: URL?
  }
}

struct ClipRecordDetailHTMLWebView: NSViewRepresentable {
  let html: String
  let backgroundColor: NSColor?
  let colorScheme: ColorScheme?
  let isMonospaced: Bool
  let usesAdaptiveDefaultForegroundColor: Bool

  init(
    html: String,
    backgroundColor: NSColor? = nil,
    colorScheme: ColorScheme? = nil,
    isMonospaced: Bool = false,
    usesAdaptiveDefaultForegroundColor: Bool = false
  ) {
    self.html = html
    self.backgroundColor = backgroundColor
    self.colorScheme = colorScheme
    self.isMonospaced = isMonospaced
    self.usesAdaptiveDefaultForegroundColor = usesAdaptiveDefaultForegroundColor
  }

  func makeNSView(context: Context) -> WKWebView {
    let webView = WKWebView()
    webView.setValue(false, forKey: "drawsBackground")
    webView.wantsLayer = true
    webView.layer?.backgroundColor = (backgroundColor ?? .clear).cgColor
    return webView
  }

  func updateNSView(_ webView: WKWebView, context: Context) {
    let pageBackgroundColor =
      ClipRecordRichTextBackgroundResolver.cssString(for: backgroundColor) ?? "transparent"
    let colorSchemeRule = colorScheme.map { scheme in
      "color-scheme: \(scheme == .dark ? "dark" : "light");"
    } ?? ""
    let fontFamily =
      isMonospaced
      ? #"ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, "Liberation Mono", monospace"#
      : #"-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif"#
    let defaultTextColorRule =
      usesAdaptiveDefaultForegroundColor
      ? "color: \(ClipRecordRichTextDefaultForegroundResolver.cssColor(for: colorScheme));"
      : ""
    let htmlWithSystemFont = """
      <html>
      <head>
      <style>
      html {
        min-height: 100%;
        background-color: \(pageBackgroundColor);
        \(colorSchemeRule)
      }
      body {
        min-height: 100vh;
        box-sizing: border-box;
        background-color: \(pageBackgroundColor);
        \(colorSchemeRule)
        padding: 14px;
        margin: 0;
        font-family: \(fontFamily);
        font-size: 14px;
        line-height: 1.45;
        \(defaultTextColorRule)
      }
      pre, code, kbd, samp, tt {
        font-family: inherit;
      }
      </style>
      </head>
      <body>
      \(html)
      </body>
      </html>
      """

    webView.layer?.backgroundColor = (backgroundColor ?? .clear).cgColor
    webView.loadHTMLString(htmlWithSystemFont, baseURL: nil)
  }
}

struct ClipRecordDetailAVPlayerView: NSViewRepresentable {
  let url: URL

  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  func makeNSView(context: Context) -> AVPlayerView {
    let playerView = AVPlayerView()
    playerView.controlsStyle = .inline
    playerView.videoGravity = .resizeAspect
    playerView.player = context.coordinator.player(for: url)
    return playerView
  }

  func updateNSView(_ playerView: AVPlayerView, context: Context) {
    playerView.player = context.coordinator.player(for: url)
  }

  static func dismantleNSView(_ playerView: AVPlayerView, coordinator: Coordinator) {
    playerView.player?.pause()
    playerView.player = nil
    coordinator.player?.pause()
    coordinator.player = nil
  }

  final class Coordinator {
    var currentURL: URL?
    var player: AVPlayer?

    func player(for url: URL) -> AVPlayer {
      if currentURL != url {
        player?.pause()
        player = AVPlayer(url: url)
        player?.allowsExternalPlayback = false
        currentURL = url
      }

      if let player {
        return player
      }

      let player = AVPlayer(url: url)
      player.allowsExternalPlayback = false
      self.player = player
      currentURL = url
      return player
    }
  }
}
