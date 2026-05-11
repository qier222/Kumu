import XCTest

@testable import Kumu

final class PixelCatDonationPromptScheduleTests: XCTestCase {
  func test_shouldNotPresentWithoutInstallDate() {
    XCTAssertFalse(
      PixelCatDonationPromptSchedule.shouldPresent(
        now: Date(timeIntervalSince1970: 1_000),
        installedAt: nil,
        lastPromptAt: nil,
        hasAdopted: false
      ))
  }

  func test_shouldNotPresentWhenAlreadyAdopted() {
    let installedAt = Date(timeIntervalSince1970: 0)
    let now = installedAt.addingTimeInterval(PixelCatDonationPromptSchedule.firstPromptDelay)

    XCTAssertFalse(
      PixelCatDonationPromptSchedule.shouldPresent(
        now: now,
        installedAt: installedAt,
        lastPromptAt: nil,
        hasAdopted: true
      ))
  }

  func test_shouldPresentAfterSevenDays() {
    let installedAt = Date(timeIntervalSince1970: 0)
    let now = installedAt.addingTimeInterval(PixelCatDonationPromptSchedule.firstPromptDelay)

    XCTAssertTrue(
      PixelCatDonationPromptSchedule.shouldPresent(
        now: now,
        installedAt: installedAt,
        lastPromptAt: nil,
        hasAdopted: false
      ))
  }

  func test_shouldNotPresentBeforeSevenDays() {
    let installedAt = Date(timeIntervalSince1970: 0)
    let now = installedAt.addingTimeInterval(PixelCatDonationPromptSchedule.firstPromptDelay - 1)

    XCTAssertFalse(
      PixelCatDonationPromptSchedule.shouldPresent(
        now: now,
        installedAt: installedAt,
        lastPromptAt: nil,
        hasAdopted: false
      ))
  }

  func test_shouldRepeatAfterThirtyDaysFromLastPrompt() {
    let installedAt = Date(timeIntervalSince1970: 0)
    let lastPromptAt = installedAt.addingTimeInterval(
      PixelCatDonationPromptSchedule.firstPromptDelay)
    let now = lastPromptAt.addingTimeInterval(PixelCatDonationPromptSchedule.repeatPromptDelay)

    XCTAssertTrue(
      PixelCatDonationPromptSchedule.shouldPresent(
        now: now,
        installedAt: installedAt,
        lastPromptAt: lastPromptAt,
        hasAdopted: false
      ))
  }

  func test_shouldNotRepeatBeforeThirtyDaysFromLastPrompt() {
    let installedAt = Date(timeIntervalSince1970: 0)
    let lastPromptAt = installedAt.addingTimeInterval(
      PixelCatDonationPromptSchedule.firstPromptDelay)
    let now = lastPromptAt.addingTimeInterval(PixelCatDonationPromptSchedule.repeatPromptDelay - 1)

    XCTAssertFalse(
      PixelCatDonationPromptSchedule.shouldPresent(
        now: now,
        installedAt: installedAt,
        lastPromptAt: lastPromptAt,
        hasAdopted: false
      ))
  }
}
