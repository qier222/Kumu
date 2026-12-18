import Foundation
import Logging

/// 应用级别的通知消息
public enum Notifications {

  // MainWindow 显示时的通知
  public struct MainWindowShown: Message {
    public static var name: Notification.Name { Notification.Name("MainWindowShown") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      return MainWindowShown()
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      return Notification(name: name, object: object, userInfo: nil)
    }
  }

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

  public struct VideoThumbnailUpdated: Message {
    public let recordID: UUID
    public let fileID: UUID
    public let thumbnail: Data?
    public let videoMetadata: String?

    public static var name: Notification.Name { Notification.Name("VideoThumbnailUpdated") }

    public static func makeMessage(_ notification: Notification) -> Self? {
      guard
        let userInfo = notification.userInfo,
        let recordID = userInfo["recordID"] as? UUID,
        let fileID = userInfo["fileID"] as? UUID
      else {
        return nil
      }

      let thumbnail = userInfo["thumbnail"] as? Data
      return VideoThumbnailUpdated(
        recordID: recordID,
        fileID: fileID,
        thumbnail: thumbnail,
        videoMetadata: userInfo["videoMetadata"] as? String
      )
    }

    public static func makeNotification(_ message: Self, object: AnyObject?) -> Notification {
      if let videoMetadata = message.videoMetadata {
        VideoFileMetadataCache.storeEncodedMetadata(videoMetadata, for: message.fileID)
      }
      if let thumbnail = message.thumbnail {
        VideoThumbnailCache.storeThumbnail(thumbnail, for: message.fileID)
      }

      var userInfo: [String: Any] = [
        "recordID": message.recordID,
        "fileID": message.fileID,
      ]
      if let thumbnail = message.thumbnail {
        userInfo["thumbnail"] = thumbnail
      }
      if let videoMetadata = message.videoMetadata {
        userInfo["videoMetadata"] = videoMetadata
      }

      return Notification(
        name: name,
        object: object,
        userInfo: userInfo
      )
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
