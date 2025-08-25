import Defaults
import SwiftUI

public struct MainWindow: View {

  public init() {}

  public var body: some View {
    ClipRecordListView()
      .background(.clear)
      .background(
        VisualEffectView(material: .menu, blendingMode: .behindWindow)
      )
      .cornerRadius(26)
      .preferredColorScheme(.light)
    // .overlay(alignment: .top) {
    //   VerticalTopBar()
    // }
  }

}
