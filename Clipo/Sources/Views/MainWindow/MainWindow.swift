import SwiftUI

public struct MainWindow: View {
  @Environment(AppState.self) private var appState

  public var body: some View {
    ClipRecordListView()
      .background(.clear)
      .background(
        VisualEffectView(material: .menu, blendingMode: .behindWindow)
      )
      .cornerRadius(26)
      .onTapGesture {
        appState.isSearchFocused = false
      }
  }
}
