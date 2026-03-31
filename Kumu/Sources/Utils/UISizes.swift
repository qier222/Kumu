import Foundation

struct UISizes {
  static let CardSize = CGSize(width: 248, height: 224)  // 卡片的大小
  static let CardMargin: CGFloat = 12  // 卡片之间的间距
  static let CardPadding: CGFloat = 10  // 卡片内边距
  static let CardBottomViewHeight: CGFloat = 50  // 卡片底部视图的高度
  static let CardContentWidth: CGFloat = CardSize.width - CardPadding * 2  // 卡片内容宽度
  static let VerticalMainWindowWidth: CGFloat = CardSize.width + CardMargin * 2  // 垂直主窗口宽度
  static let HorizontalMainWindowHeight: CGFloat = 360  // 水平主窗口高度
  static let MainWindowMargin: CGFloat = 8  // 主窗口内边距
}
