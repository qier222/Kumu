import SwiftUI

public struct MainWindow: View {
  public var body: some View {
    ClipRecordListView()
      .background(.clear)
      .background(
        VisualEffectView(material: .menu, blendingMode: .behindWindow)
      )
      .cornerRadius(26)
  }
}
