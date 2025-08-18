import AppKit
import SwiftUI
import WebKit

struct HTMLWebView: NSViewRepresentable {
  let html: String

  func makeNSView(context: Context) -> WKWebView {
    return WKWebView()
  }

  func updateNSView(_ view: WKWebView, context: Context) {
    let htmlWithTransparentBackground = """
      <html>
      <head>
      <style>
      body { background-color: transparent; }
      </style>
      </head>
      <body>
      \(html)
      </body>
      </html>
      """
    view.loadHTMLString(htmlWithTransparentBackground, baseURL: nil)
    view.setValue(false, forKey: "drawsBackground")
    view.wantsLayer = true
    view.layer?.backgroundColor = NSColor.clear.cgColor
  }
}
