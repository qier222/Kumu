import Defaults
import SwiftData
import SwiftUI
import SwiftUIIntrospect

public struct ClipRecordListView: View {
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom

    ScrollView {
      ClipRecordListContentView()
    }
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
    }
    .scrollEdgeEffectStyle(.soft, for: .vertical)
    // .safeAreaBar(
    //   edge: .top,
    //   content: {
    //     VerticalTopBar()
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
    .overlay(alignment: .bottom) {
      if isHorizontal {
        HorizontalBottomBar()
      } else {
        VerticalBottomBar()
      }
    }
  }
}
