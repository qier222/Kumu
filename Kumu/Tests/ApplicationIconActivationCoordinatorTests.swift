import XCTest

@testable import Kumu

@MainActor
final class ApplicationIconActivationCoordinatorTests: XCTestCase {
  func testLaunchpadLaunchCreatesAndShowsMainWindow() {
    var events: [String] = []
    let coordinator = ApplicationIconActivationCoordinator(
      createMainWindowIfNeeded: { events.append("create") },
      showMainWindow: { events.append("show") }
    )

    coordinator.presentMainWindowAfterLaunch(wasLaunchedAtLogin: false)

    XCTAssertEqual(events, ["create", "show"])
  }

  func testLoginLaunchCreatesMainWindowWithoutShowingIt() {
    var events: [String] = []
    let coordinator = ApplicationIconActivationCoordinator(
      createMainWindowIfNeeded: { events.append("create") },
      showMainWindow: { events.append("show") }
    )

    coordinator.presentMainWindowAfterLaunch(wasLaunchedAtLogin: true)

    XCTAssertEqual(events, ["create"])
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
