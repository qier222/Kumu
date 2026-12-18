import Foundation
import XCTest

@testable import Kumu

final class DateExtensionsTests: XCTestCase {
  private var calendar: Calendar = Calendar.current
  private var originalLanguage: String?

  override func setUp() {
    super.setUp()
    originalLanguage = L10n.shared.language
    L10n.shared.language = "en"
  }

  override func tearDown() {
    if let originalLanguage {
      L10n.shared.language = originalLanguage
    }
    originalLanguage = nil
    super.tearDown()
  }

  private func adding(_ component: Calendar.Component, value: Int, to base: Date) -> Date {
    return calendar.date(byAdding: component, value: value, to: base)!
  }

  func test_relativeDescription_justNow() {
    let now = Date()
    let tenSecondsAgo = now.addingTimeInterval(-10)
    XCTAssertEqual(tenSecondsAgo.relativeDescription(), "now")
  }

  func test_relativeDescription_minutes() {
    let now = Date()
    let date = adding(.minute, value: -20, to: now)
    XCTAssertEqual(date.relativeDescription(), "20 minutes ago")

    let oneMinuteAgo = adding(.minute, value: -1, to: now)
    XCTAssertEqual(
      oneMinuteAgo.relativeDescription(), "1 minute ago")
  }

  func test_relativeDescription_hours() {
    let now = Date()
    let date = adding(.hour, value: -3, to: now)
    XCTAssertEqual(date.relativeDescription(), "3 hours ago")

    let oneHourAgo = adding(.hour, value: -1, to: now)
    XCTAssertEqual(
      oneHourAgo.relativeDescription(), "1 hour ago")
  }

  func test_relativeDescription_yesterday_and_dayBeforeYesterday() {
    let now = Date()
    let yesterday = adding(.day, value: -1, to: now)
    XCTAssertEqual(yesterday.relativeDescription(), "yesterday")

    let dayBeforeYesterday = adding(.day, value: -2, to: now)
    // 英文未特化前天，期望 2 days ago
    XCTAssertEqual(
      dayBeforeYesterday.relativeDescription(), "2 days ago")
  }

  func test_relativeDescription_days() {
    let now = Date()
    let fiveDaysAgo = adding(.day, value: -5, to: now)
    XCTAssertEqual(
      fiveDaysAgo.relativeDescription(), "5 days ago")
  }

  func test_relativeDescription_lastWeek_and_weeks() {
    let now = Date()
    let lastWeek = adding(.day, value: -7, to: now)
    XCTAssertEqual(lastWeek.relativeDescription(), "last week")

    let twoWeeksAgo = adding(.day, value: -14, to: now)
    XCTAssertEqual(
      twoWeeksAgo.relativeDescription(), "2 weeks ago")
  }

  func test_relativeDescription_months() {
    let now = Date()
    let lastMonth = adding(.month, value: -1, to: now)
    XCTAssertEqual(lastMonth.relativeDescription(), "last month")

    let fiveMonthsAgo = adding(.month, value: -5, to: now)
    XCTAssertEqual(
      fiveMonthsAgo.relativeDescription(), "5 months ago")
  }

  func test_relativeDescription_years() {
    let now = Date()

    let lastYear = adding(.year, value: -1, to: now)
    XCTAssertEqual(lastYear.relativeDescription(), "last year")

    let twoYearsAgo = adding(.year, value: -2, to: now)
    XCTAssertEqual(
      twoYearsAgo.relativeDescription(), "2 years ago")
  }
}
