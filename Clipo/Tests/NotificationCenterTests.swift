import XCTest

@testable import Clipo

@available(macOS 15.0, *)
final class NotificationCenterTests: XCTestCase {

  func testMainWindowClickedNotification() {
    let expectation = XCTestExpectation(description: "Main window clicked notification received")

    // 创建观察者
    let token = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.MainWindowClicked.self
    ) { _ in
      expectation.fulfill()
    }

    // 发送通知
    let message = Notifications.MainWindowClicked()
    NotificationCenter.default.post(message, subject: nil)

    wait(for: [expectation], timeout: 1.0)
    token.remove()
  }

  func testMainWindowHiddenNotification() {
    let expectation = XCTestExpectation(
      description: "Main window hidden notification received")

    let token = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.MainWindowHidden.self
    ) { _ in
      expectation.fulfill()
    }

    let message = Notifications.MainWindowHidden()
    NotificationCenter.default.post(message, subject: nil)

    wait(for: [expectation], timeout: 1.0)
    token.remove()
  }

  func testNotificationSerialization() {
    // 测试通知的序列化和反序列化
    let originalMessage = Notifications.MainWindowClicked()
    let notification = Notifications.MainWindowClicked.makeNotification(
      originalMessage, object: nil)
    let deserializedMessage = Notifications.MainWindowClicked.makeMessage(notification)

    XCTAssertNotNil(deserializedMessage)
  }

  func testMultipleObservers() {
    let expectation1 = XCTestExpectation(description: "First observer received notification")
    let expectation2 = XCTestExpectation(description: "Second observer received notification")

    let token1 = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.MainWindowClicked.self
    ) { _ in
      expectation1.fulfill()
    }

    let token2 = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.MainWindowClicked.self
    ) { _ in
      expectation2.fulfill()
    }

    let message = Notifications.MainWindowClicked()
    NotificationCenter.default.post(message, subject: nil)

    wait(for: [expectation1, expectation2], timeout: 1.0)
    token1.remove()
    token2.remove()
  }

  func testObserverTokenCleanup() {
    var token: NotificationObserverToken? = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.MainWindowClicked.self
    ) { _ in
      XCTFail("Should not receive notification after cleanup")
    }

    // 清理观察者
    token?.remove()
    token = nil

    // 发送通知，应该不会触发观察者
    let message = Notifications.MainWindowClicked()
    NotificationCenter.default.post(message, subject: nil)

    // 等待一小段时间确保没有意外触发
    Thread.sleep(forTimeInterval: 0.1)
  }
}
