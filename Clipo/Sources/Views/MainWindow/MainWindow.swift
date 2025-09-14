import Logging
import SwiftUI

public struct MainWindow: View {
  @Environment(AppState.self) private var appState
  private let logger = Logger(label: "com.getclipo.main-window")

  public var body: some View {
    ClipRecordListView()
      .background(.clear)
      .background(
        VisualEffectView(material: .menu, blendingMode: .behindWindow)
      )
      .cornerRadius(26)
      .onTapGesture {
        let mainWindowClickedMessage = Notifications.MainWindowClicked()
        NotificationCenter.default.post(mainWindowClickedMessage, subject: nil)

        let lostFocusMessage = Notifications.SearchBoxLostFocus()
        NotificationCenter.default.post(lostFocusMessage, subject: nil)
      }
  }
}
