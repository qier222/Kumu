import Logging
import SwiftUI

public struct MainWindow: View {
  @Environment(AppState.self) private var appState
  private let logger = Logger(label: Constants.loggerLabel("main-window"))
  @Environment(\.openWindow) private var openWindow
  private let cornerRadius: CGFloat = 26
  private let borderLineWidth: CGFloat = 1

  public var body: some View {
    ClipRecordListView()
      .background(.clear)
      .background(
        VisualEffectView(material: .menu, blendingMode: .behindWindow)
      )
      .overlay {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
          .stroke(.white.opacity(0.8), lineWidth: borderLineWidth)
      }
      .cornerRadius(cornerRadius)
      .onTapGesture {
        let mainWindowClickedMessage = Notifications.MainWindowClicked()
        NotificationCenter.default.post(mainWindowClickedMessage, subject: nil)

        let lostFocusMessage = Notifications.SearchBoxLostFocus()
        NotificationCenter.default.post(lostFocusMessage, subject: nil)
      }
      .onShortcut("⌘,") {
        openWindow(id: "preferences")
        Services.shared.mainWindowManager.hide()
      }
      .onShortcut("Esc") {
        Services.shared.mainWindowManager.hide()
      }
      .onShortcut("⌘F") {
        appState.enterSearchMode()
      }
  }
}
