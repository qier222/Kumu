import Logging
import SwiftUI

public struct MainWindow: View {
  @Environment(AppState.self) private var appState
  @ObservedObject private var l10n = L10n.shared
  private let logger = Logger(label: Constants.loggerLabel("main-window"))
  @Environment(\.openWindow) private var openWindow
  private let cornerRadius: CGFloat = MainWindowAppearance.cornerRadius

  public var body: some View {
    ClipRecordListView()
      .overlay(alignment: .bottom) {
        VStack(spacing: 8) {
          if let toastMessage = appState.toastMessage {
            HStack(spacing: 6) {
              Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.orange)

              Text(toastMessage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            .allowsHitTesting(false)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
          }

          if appState.shouldShowInMemoryFallbackBanner {
            HStack(spacing: 8) {
              Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.orange)

              Text(l10n["storage.fallback_warning"])
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(2)

              Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                  appState.dismissInMemoryFallbackBanner()
                }
              } label: {
                Image(systemName: "xmark")
                  .font(.system(size: 10, weight: .semibold))
                  .foregroundStyle(.secondary)
                  .frame(width: 18, height: 18)
                  .contentShape(Circle())
              }
              .buttonStyle(.plain)
              .accessibilityLabel(l10n["storage.fallback_dismiss"])
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
          }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
      }
      .animation(.easeInOut(duration: 0.2), value: appState.toastMessage)
      .animation(.easeInOut(duration: 0.2), value: appState.shouldShowInMemoryFallbackBanner)
      .background(.clear)
      .background(
        VisualEffectView(
          material: MainWindowAppearance.backdropMaterial,
          blendingMode: MainWindowAppearance.backdropBlendingMode
        )
      )
      .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
      .onTapGesture {
        let mainWindowClickedMessage = Notifications.MainWindowClicked()
        NotificationCenter.default.post(mainWindowClickedMessage, subject: nil)

        let lostFocusMessage = Notifications.SearchBoxLostFocus()
        NotificationCenter.default.post(lostFocusMessage, subject: nil)
      }
      .onShortcut("⌘,") {
        WindowPresenter.showWindow(id: "preferences") {
          openWindow(id: "preferences")
        }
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
