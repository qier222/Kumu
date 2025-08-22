import Foundation
import XCTest

@testable import Clipo

final class DateExtensionsTests: XCTestCase {
  private var calendar: Calendar = Calendar.current

  private func adding(_ component: Calendar.Component, value: Int, to base: Date) -> Date {
    return calendar.date(byAdding: component, value: value, to: base)!
  }

  func test_relativeDescription_justNow() {
    let now = Date()
    let tenSecondsAgo = now.addingTimeInterval(-10)
    XCTAssertEqual(tenSecondsAgo.relativeDescription(locale: Locale(identifier: "zh-CN")), "刚刚")
    XCTAssertEqual(tenSecondsAgo.relativeDescription(locale: Locale(identifier: "en_US")), "now")
  }

  func test_relativeDescription_minutes() {
    let now = Date()
    let date = adding(.minute, value: -20, to: now)
    XCTAssertEqual(date.relativeDescription(locale: Locale(identifier: "zh-CN")), "20 分钟前")
    XCTAssertEqual(date.relativeDescription(locale: Locale(identifier: "en_US")), "20 minutes ago")

    let oneMinuteAgo = adding(.minute, value: -1, to: now)
    XCTAssertEqual(
      oneMinuteAgo.relativeDescription(locale: Locale(identifier: "en_US")), "1 minute ago")
  }

  func test_relativeDescription_hours() {
    let now = Date()
    let date = adding(.hour, value: -3, to: now)
    XCTAssertEqual(date.relativeDescription(locale: Locale(identifier: "zh-CN")), "3 小时前")
    XCTAssertEqual(date.relativeDescription(locale: Locale(identifier: "en_US")), "3 hours ago")

    let oneHourAgo = adding(.hour, value: -1, to: now)
    XCTAssertEqual(
      oneHourAgo.relativeDescription(locale: Locale(identifier: "en_US")), "1 hour ago")
  }

  func test_relativeDescription_yesterday_and_dayBeforeYesterday() {
    let now = Date()
    let yesterday = adding(.day, value: -1, to: now)
    XCTAssertEqual(yesterday.relativeDescription(locale: Locale(identifier: "zh-CN")), "昨天")
    XCTAssertEqual(yesterday.relativeDescription(locale: Locale(identifier: "en_US")), "yesterday")

    let dayBeforeYesterday = adding(.day, value: -2, to: now)
    XCTAssertEqual(
      dayBeforeYesterday.relativeDescription(locale: Locale(identifier: "zh-CN")), "前天")
    // 英文未特化前天，期望 2 days ago
    XCTAssertEqual(
      dayBeforeYesterday.relativeDescription(locale: Locale(identifier: "en_US")), "2 days ago")
  }

  func test_relativeDescription_days() {
    let now = Date()
    let fiveDaysAgo = adding(.day, value: -5, to: now)
    XCTAssertEqual(fiveDaysAgo.relativeDescription(locale: Locale(identifier: "zh-CN")), "5 天前")
    XCTAssertEqual(
      fiveDaysAgo.relativeDescription(locale: Locale(identifier: "en_US")), "5 days ago")
  }

  func test_relativeDescription_lastWeek_and_weeks() {
    let now = Date()
    let lastWeek = adding(.day, value: -7, to: now)
    XCTAssertEqual(lastWeek.relativeDescription(locale: Locale(identifier: "zh-CN")), "上周")
    XCTAssertEqual(lastWeek.relativeDescription(locale: Locale(identifier: "en_US")), "last week")

    let twoWeeksAgo = adding(.day, value: -14, to: now)
    XCTAssertEqual(twoWeeksAgo.relativeDescription(locale: Locale(identifier: "zh-CN")), "2 周前")
    XCTAssertEqual(
      twoWeeksAgo.relativeDescription(locale: Locale(identifier: "en_US")), "2 weeks ago")
  }

  func test_relativeDescription_months() {
    let now = Date()
    let lastMonth = adding(.month, value: -1, to: now)
    XCTAssertEqual(lastMonth.relativeDescription(locale: Locale(identifier: "zh-CN")), "上个月")
    XCTAssertEqual(lastMonth.relativeDescription(locale: Locale(identifier: "en_US")), "last month")

    let fiveMonthsAgo = adding(.month, value: -5, to: now)
    XCTAssertEqual(fiveMonthsAgo.relativeDescription(locale: Locale(identifier: "zh-CN")), "5 个月前")
    XCTAssertEqual(
      fiveMonthsAgo.relativeDescription(locale: Locale(identifier: "en_US")), "5 months ago")
  }

  func test_relativeDescription_years() {
    let now = Date()

    let lastYear = adding(.year, value: -1, to: now)
    XCTAssertEqual(lastYear.relativeDescription(locale: Locale(identifier: "zh-CN")), "去年")
    XCTAssertEqual(lastYear.relativeDescription(locale: Locale(identifier: "en_US")), "last year")

    let twoYearsAgo = adding(.year, value: -2, to: now)
    XCTAssertEqual(twoYearsAgo.relativeDescription(locale: Locale(identifier: "zh-CN")), "2 年前")
    XCTAssertEqual(
      twoYearsAgo.relativeDescription(locale: Locale(identifier: "en_US")), "2 years ago")
  }
}
