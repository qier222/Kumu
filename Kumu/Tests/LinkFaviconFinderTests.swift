import Foundation
import SwiftSoup
import XCTest

@testable import Kumu

final class LinkFaviconFinderTests: XCTestCase {
  func testSiteURLUsesOriginForDeepLinks() {
    let url = URL(string: "https://x.com/jack/status/20?ref=share#reply")!

    XCTAssertEqual(LinkFaviconFinder.siteURL(for: url)?.absoluteString, "https://x.com/")
  }

  func testSiteURLKeepsLocalDevelopmentPorts() {
    let url = URL(string: "http://localhost:8080/posts/1")!

    XCTAssertEqual(LinkFaviconFinder.siteURL(for: url)?.absoluteString, "http://localhost:8080/")
  }

  func testFaviconCandidatesIgnorePreviewImages() throws {
    let html = """
      <html>
        <head>
          <meta property="og:image" content="https://cdn.example.com/post-preview.png">
          <meta name="thumbnail" content="https://cdn.example.com/author-avatar.png">
          <link rel="shortcut icon" href="/favicon.ico" sizes="32x32">
          <link rel="apple-touch-icon" href="/apple-touch.png" sizes="180x180">
        </head>
      </html>
      """
    let document = try SwiftSoup.parse(html, "https://example.com/posts/1")
    let baseURL = URL(string: "https://example.com/")!

    let candidateURLs = try LinkFaviconFinder.faviconCandidates(in: document, baseURL: baseURL)
      .map(\.url.absoluteString)

    XCTAssertEqual(
      candidateURLs,
      [
        "https://example.com/apple-touch.png",
        "https://example.com/favicon.ico",
      ])
  }
}
