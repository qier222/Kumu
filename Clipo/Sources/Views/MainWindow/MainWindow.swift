import Defaults
import SwiftUI

public struct MainWindow: View {
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public init() {}

  public var body: some View {
    ClipRecordListView()
      .background(.clear)
      .background(
        VisualEffectView(material: .menu, blendingMode: .behindWindow)
      )
      .cornerRadius(26)
      .onChange(of: panelDockEdge) { _, _ in
        Services.shared.mainWindowManager.updateWindowFrameForDockEdgeChange()
      }
      .preferredColorScheme(.light)
    // .overlay(alignment: .top) {
    //   VerticalTopBar()
    // }
  }

}
