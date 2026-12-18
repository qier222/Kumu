import Defaults
import SwiftData
import SwiftUI

public struct ClipRecordListView: View {
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom

    ClipRecordListContentView()
    // .safeAreaBar(
    //   edge: .top,
    //   content: {
    //     // VerticalTopBar()
    //     HorizontalBottomBar()
    //   }
    // )
    // .safeAreaBar(
    //   edge: .bottom,
    //   content: {
    //     if isHorizontal {
    //       HorizontalBottomBar()
    //     } else {
    //       VerticalBottomBar()
    //     }
    //   }
    // )
    .overlay(alignment: .top) {
      if isHorizontal {
        HorizontalToolbar()
      } else {
        VerticalBottomBar()
      }
    }
  }
}
