import Foundation

enum CardContentPresentation: Equatable {
  case fixed
  case scrollEdgeFade

  static func presentation(improvesListScrollingPerformance: Bool) -> CardContentPresentation {
    improvesListScrollingPerformance ? .fixed : .scrollEdgeFade
  }
}

enum CardPreviewLayout {
  static let contentHeight: CGFloat = UISizes.CardSize.height - UISizes.CardBottomViewHeight

  static func richTextBackgroundCoversFooter(for presentation: CardContentPresentation) -> Bool {
    presentation == .scrollEdgeFade
  }

  static func richTextContentBottomCornerRadius(for presentation: CardContentPresentation) -> CGFloat {
    0
  }

  static func richTextFooterUsesPayloadColorScheme(for presentation: CardContentPresentation) -> Bool {
    presentation == .scrollEdgeFade
  }
}
