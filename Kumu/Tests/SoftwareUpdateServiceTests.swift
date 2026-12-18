import Foundation
import XCTest

@testable import Kumu

final class SoftwareUpdateServiceTests: XCTestCase {
  func testDefaultSparkleFeedURLPointsToGitHubReleasesLatestAppcast() {
    XCTAssertEqual(
      Constants.defaultSparkleFeedURL.absoluteString,
      "https://github.com/qier222/Kumu/releases/latest/download/appcast.xml"
    )
    XCTAssertEqual(
      Constants.githubReleasesURL.absoluteString,
      "https://github.com/qier222/Kumu/releases"
    )
  }

  func testConfigurationAcceptsValidGitHubReleasesFeedAndPublicKey() {
    let config = SoftwareUpdateService.Configuration.resolve(infoDictionary: [
      "SUFeedURL": "  https://github.com/qier222/Kumu/releases/latest/download/appcast.xml \n",
      "SUPublicEDKey": "  HeihVVEUf3cmacLdDcC/pPY/A9zE/MyRsua/aQNOhiQ=  ",
    ])

    XCTAssertTrue(config.isUsable)
    XCTAssertEqual(
      config.feedURL,
      "https://github.com/qier222/Kumu/releases/latest/download/appcast.xml"
    )
    XCTAssertEqual(config.publicKey, "HeihVVEUf3cmacLdDcC/pPY/A9zE/MyRsua/aQNOhiQ=")
    XCTAssertEqual(config.parsedFeedURL, Constants.defaultSparkleFeedURL)
  }

  func testConfigurationRejectsInvalidFeedURLs() {
    let validKey = "HeihVVEUf3cmacLdDcC/pPY/A9zE/MyRsua/aQNOhiQ="
    let invalidFeeds = [
      "",
      "   ",
      "http://github.com/qier222/Kumu/releases/latest/download/appcast.xml",
      "https:///appcast.xml",
      "$(SPARKLE_FEED_URL)",
      "not a url",
    ]

    for feed in invalidFeeds {
      let config = SoftwareUpdateService.Configuration.resolve(infoDictionary: [
        "SUFeedURL": feed,
        "SUPublicEDKey": validKey,
      ])
      XCTAssertFalse(config.isUsable, "Expected feed '\(feed)' to be rejected")
    }
  }

  func testConfigurationRejectsMissingPlaceholderOrUnexpandedPublicKey() {
    let validFeed = Constants.defaultSparkleFeedURL.absoluteString
    let invalidKeys = [
      "",
      "   ",
      "$(SPARKLE_PUBLIC_ED_KEY)",
      SoftwareUpdateService.Configuration.placeholderPublicKey,
    ]

    for key in invalidKeys {
      let config = SoftwareUpdateService.Configuration.resolve(infoDictionary: [
        "SUFeedURL": validFeed,
        "SUPublicEDKey": key,
      ])
      XCTAssertFalse(config.isUsable, "Expected public key '\(key)' to be rejected")
    }
  }

  func testServiceExposesResolvedFeedURLAndDisabledStateWhenNotStarted() {
    let unconfiguredService = SoftwareUpdateService(infoDictionary: [:], startUpdater: false)
    XCTAssertFalse(unconfiguredService.isConfigured)
    XCTAssertNil(unconfiguredService.feedURL)
    XCTAssertFalse(unconfiguredService.automaticallyChecksForUpdates)

    let configuredDryRunService = SoftwareUpdateService(
      infoDictionary: [
        "SUFeedURL": Constants.defaultSparkleFeedURL.absoluteString,
        "SUPublicEDKey": "HeihVVEUf3cmacLdDcC/pPY/A9zE/MyRsua/aQNOhiQ=",
      ],
      startUpdater: false
    )
    XCTAssertTrue(configuredDryRunService.configuration.isUsable)
    XCTAssertEqual(configuredDryRunService.feedURL, Constants.defaultSparkleFeedURL)
    XCTAssertFalse(configuredDryRunService.isConfigured)
  }
}
