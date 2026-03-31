import Foundation
import Logging

/// 应用级别的通知消息
public enum Notifications {

  // MainWindow 隐藏时的通知
  public struct MainWindowHidden: Message {
    public static var name: Notification.Name { Notification.Name("MainWindowHidden") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return MainWindowHidden()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }

  // 点击 MainWindow 时发送的通知
  public struct MainWindowClicked: Message {
    public static var name: Notification.Name { Notification.Name("MainWindowClicked") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return MainWindowClicked()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }

  public struct SearchBoxLostFocus: Message {
    public static var name: Notification.Name { Notification.Name("SearchBoxLostFocus") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return SearchBoxLostFocus()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }

  public struct SearchBoxRequestFocus: Message {
    public static var name: Notification.Name { Notification.Name("SearchBoxRequestFocus") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return SearchBoxRequestFocus()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }

  // 滚动到剪贴板记录列表顶部的通知
  public struct ClipRecordListScrollToTop: Message {
    public static var name: Notification.Name { Notification.Name("ClipRecordListScrollToTop") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return ClipRecordListScrollToTop()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }

  // 切换到下一个空间
  public struct SelectNextSpace: Message {
    public static var name: Notification.Name { Notification.Name("SelectNextSpace") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return SelectNextSpace()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }

  // 切换到上一个空间
  public struct SelectPreviousSpace: Message {
    public static var name: Notification.Name { Notification.Name("SelectPreviousSpace") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return SelectPreviousSpace()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }
}
