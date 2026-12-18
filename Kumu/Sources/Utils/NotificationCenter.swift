import Foundation
import Logging

public protocol Message {
  associatedtype Subject
  static var name: Notification.Name { get }

  /// 从 Notification 创建消息
  static func makeMessage(_ notification: Notification) -> Self?

  /// 从消息创建 Notification
  static func makeNotification(_ message: Self, object: Self.Subject?) -> Notification
}

extension NotificationCenter {

  /// 发布类型安全的消息
  /// - Parameters:
  ///   - message: 要发布的消息
  ///   - subject: 消息关联的对象
  public func post<M: Message>(_ message: M, subject: M.Subject?) {
    let notification = M.makeNotification(message, object: subject)
    post(notification)
  }

  /// 添加类型安全的观察者
  /// - Parameters:
  ///   - object: 要观察的对象
  ///   - messageType: 消息类型
  ///   - queue: 执行队列
  ///   - handler: 处理闭包
  /// - Returns: 观察者令牌
  public func addObserver<M: Message>(
    of object: M.Subject?,
    for messageType: M.Type,
    queue: OperationQueue? = nil,
    handler: @escaping (M) -> Void
  ) -> NotificationObserverToken {
    let token = addObserver(
      forName: M.name,
      object: object,
      queue: queue
    ) { notification in
      guard let message = M.makeMessage(notification) else {
        return
      }
      handler(message)
    }

    return NotificationObserverToken(notificationCenter: self, token: token)
  }

}

/// 观察者令牌，用于管理通知观察者的生命周期
public final class NotificationObserverToken {
  private let notificationCenter: NotificationCenter
  private let token: NSObjectProtocol

  public init(notificationCenter: NotificationCenter, token: NSObjectProtocol) {
    self.notificationCenter = notificationCenter
    self.token = token
  }

  deinit {
    notificationCenter.removeObserver(token)
  }

  /// 手动移除观察者
  public func remove() {
    notificationCenter.removeObserver(token)
  }
}

extension Logger {
  /// 为类型安全通知创建专用的 logger
  public static func forNotifications() -> Logger {
    return Logger(label: Constants.loggerLabel("notifications"))
  }
}
