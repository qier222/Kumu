import SwiftUI

public struct SearchBox: View {
  @Environment(AppState.self) private var appState
  @State private var searchQuery = ""
  @State private var isExpanded = false
  @FocusState private var isFocused: Bool
  @State private var hovering = false

  public var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "magnifyingglass")
        .foregroundColor(.primary)
        .font(.system(size: 13, weight: .semibold))
        .frame(width: 16, height: 16)

      if isExpanded {
        TextField("搜索", text: $searchQuery)
          .textFieldStyle(.plain)
          .focused($isFocused)
          .onChange(of: searchQuery) { _, newValue in
            handleSearchQueryChange(newValue)
          }
          .onChange(of: isFocused) { _, newValue in
            handleIsFocusedChange(newValue)
          }
          .onHover { isHovering in
            hovering = isHovering
            if isHovering {
              NSCursor.iBeam.push()  // 鼠标进入时变手型
            } else {
              NSCursor.pop()  // 鼠标离开时恢复
            }
          }

        if !searchQuery.isEmpty {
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
      width: isExpanded ? 246 : 36,
      height: 36,
      alignment: .leading
    )
    .glassEffect(.regular, in: .capsule)
    .overlay(
      Capsule()
        .stroke(isFocused ? Color.accentColor.opacity(0.4) : .clear, lineWidth: 2)
    )
    .contentShape(.capsule)
    .onTapGesture {
      if !isExpanded {
        expandSearchBox()
      }
      isFocused = true
    }
    .onChange(of: appState.isSearchFocused) { _, newValue in
      if isFocused != newValue {
        isFocused = newValue
      }
    }
  }

  private func clearSearchQuery() {
    searchQuery = ""
    appState.searchQuery = ""
  }

  private func expandSearchBox() {
    withAnimation(.easeInOut(duration: 0.2)) {
      isExpanded = true
      isFocused = true
    }
  }

  private func collapseSearchBox() {
    withAnimation(.easeInOut(duration: 0.2)) {
      isExpanded = false
      isFocused = false
    }
  }

  private func handleIsFocusedChange(_ newValue: Bool) {
    if appState.isSearchFocused != newValue {
      appState.isSearchFocused = newValue
    }

    if !isFocused && searchQuery.isEmpty {
      collapseSearchBox()
    }
  }

  private func handleSearchQueryChange(_ newValue: String) {
    let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
    appState.searchQuery = trimmed
  }
}
