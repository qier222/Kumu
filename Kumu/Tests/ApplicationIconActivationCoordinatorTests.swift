import XCTest

@testable import Kumu

@MainActor
final class ApplicationIconActivationCoordinatorTests: XCTestCase {
  func testLaunchCreatesAndShowsMainWindow() {
    var events: [String] = []
    let coordinator = ApplicationIconActivationCoordinator(
      createMainWindowIfNeeded: { events.append("create") },
      showMainWindow: { events.append("show") }
    )

    coordinator.presentMainWindowAfterLaunch()

    XCTAssertEqual(events, ["create", "show"])
  }

  func testReopenCreatesAndShowsMainWindowEvenWhenWindowsAreVisible() {
    var events: [String] = []
    let coordinator = ApplicationIconActivationCoordinator(
      createMainWindowIfNeeded: { events.append("create") },
      showMainWindow: { events.append("show") }
    )

    let shouldContinueDefaultHandling = coordinator.presentMainWindowAfterReopen(
      hasVisibleWindows: true
    )

    XCTAssertFalse(shouldContinueDefaultHandling)
    XCTAssertEqual(events, ["create", "show"])
  }

  func testReopenCreatesAndShowsMainWindowWhenNoWindowsAreVisible() {
    var events: [String] = []
    let coordinator = ApplicationIconActivationCoordinator(
      createMainWindowIfNeeded: { events.append("create") },
      showMainWindow: { events.append("show") }
    )

    let shouldContinueDefaultHandling = coordinator.presentMainWindowAfterReopen(
      hasVisibleWindows: false
    )

    XCTAssertFalse(shouldContinueDefaultHandling)
    XCTAssertEqual(events, ["create", "show"])
  }
}
