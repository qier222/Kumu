import Logging
import SwiftUI

public struct SearchBox: View {
  @Environment(AppState.self) private var appState
  @FocusState private var isFocused: Bool
  @State private var hovering = false
  @State private var observationTokens: [NotificationObserverToken] = []
  private let logger = Logger(label: Constants.loggerLabel("search-box"))

  public var body: some View {
    HStack(spacing: 8) {
      // Icon
      Image(systemName: "magnifyingglass")
        .foregroundColor(.primary)
        .font(.system(size: 13, weight: .semibold))
        .frame(width: 16, height: 16)

      if appState.isSearchExpanded {
        // TextField
        TextField(
          String(localized: "general.search"),
          text: Binding(
            get: { appState.searchQuery },
            set: { appState.searchQuery = $0 }
          )
        )
        .textFieldStyle(.plain)
        .focused($isFocused)
        .onChange(of: isFocused) { _, newValue in
          onIsFocusedChange(newValue)
        }
        .onHover { isHovering in
          onHoverChange(isHovering)
        }

        // Clear Button
        if !appState.searchQuery.isEmpty {
          Image(systemName: "xmark.circle.fill")
            .foregroundColor(.secondary)
            .buttonStyle(.plain)
            .frame(width: 16, height: 16)
            .onTapGesture {
              clearSearchQuery()
            }
        }
      }
    }
    .padding(.horizontal, 10)
    .frame(
      width: appState.isSearchExpanded ? 246 : 36,
      height: 36,
      alignment: .leading
    )
    .glassEffect(.regular, in: .capsule)
    .contentShape(.capsule)
    .onTapGesture {
      expandSearchBox()
    }
    .onAppear {
      setupNotificationObservers()
    }
    .onDisappear {
      cleanupNotificationObservers()
    }
  }

  private func clearSearchQuery() {
    appState.searchQuery = ""
    if !isFocused {
      isFocused = true
    }
  }

  private func expandSearchBox() {
    withAnimation(.easeInOut(duration: 0.2)) {
      appState.isSearchExpanded = true
      isFocused = true
    }
  }

  private func collapseSearchBox() {
    withAnimation(.easeInOut(duration: 0.2)) {
      appState.isSearchExpanded = false
      isFocused = false
    }
  }

  private func onIsFocusedChange(_ newValue: Bool) {
    if !isFocused && appState.searchQuery.isEmpty {
      collapseSearchBox()
    }
  }

  private func onHoverChange(_ newValue: Bool) {
    hovering = newValue
    if hovering {
      NSCursor.iBeam.push()
    } else {
      NSCursor.pop()
    }
  }

  private func setupNotificationObservers() {
    // 观察主窗口点击事件
    let token = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.SearchBoxLostFocus.self,
      queue: .main
    ) { _ in
      isFocused = false
    }
    observationTokens.append(token)

    // 观察请求获得焦点事件
    let focusToken = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.SearchBoxRequestFocus.self,
      queue: .main
    ) { _ in
      withAnimation(.easeInOut(duration: 0.2)) {
        appState.isSearchExpanded = true
        isFocused = true
      }
    }
    observationTokens.append(focusToken)
  }

  private func cleanupNotificationObservers() {
    observationTokens.forEach { $0.remove() }
    observationTokens.removeAll()
  }
}
