import AppKit
import SwiftData
import SwiftUI

public struct MainWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var items: [ClipRecord]
  @Environment(AppState.self) private var appState
  @AppStorage(Preferences.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public init() {}

  public var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom

    VStack(spacing: 0) {
      if isHorizontal {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) {
            ForEach(items) { item in
              if item.type == .image {
                ImageCardView(clipboardItem: item)
              } else {
                TextCardView(clipboardItem: item)
              }
            }
          }
          .padding(8)
        }
        .background(.clear)
      } else {
        ScrollView(.vertical, showsIndicators: false) {
          VStack(spacing: 8) {
            ForEach(items) { item in
              if item.type == .image {
                ImageCardView(clipboardItem: item)
              } else {
                TextCardView(clipboardItem: item)
              }
            }
          }
          .padding(8)
        }
        .background(.clear)
      }
    }
    .background(
      VisualEffectView(material: .menu, blendingMode: .behindWindow)
    )
    .cornerRadius(26)
    .preferredColorScheme(.light)
  }
}

struct MainWindow_Previews: PreviewProvider {
  static var previews: some View {
    MainWindow()
  }
}
