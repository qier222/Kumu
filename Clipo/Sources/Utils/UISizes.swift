import Foundation

struct UISizes {
  static let CardSize = CGSize(width: 248, height: 224)
  static let CardMargin: CGFloat = 8
  static let CardPadding: CGFloat = 10
  static let CardBottomViewHeight: CGFloat = 50
  static let CardContentWidth: CGFloat = CardSize.width - CardPadding * 2
  static let VerticalMainWindowWidth: CGFloat = CardSize.width + CardMargin * 2
  static let HorizontalMainWindowHeight: CGFloat = 360
  static let MainWindowMargin: CGFloat = 4
}
