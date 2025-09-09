import Logging
import SwiftData
import SwiftUI

public struct SpaceTabBar: View {
  private let logger = Logger(label: "com.getclipo.space-tabbar")
  @Query(sort: \ClipSpace.createdAt, order: .forward) private var availableSpaces: [ClipSpace]
  @Environment(AppState.self) private var appState

  public var body: some View {
    HStack {
      SpaceTabItem(
        space: historyClipSpace,
        isSelected: appState.selectedClipSpace.id == historyClipSpace.id
          && appState.searchQuery.isEmpty)
      ForEach(availableSpaces, id: \.id) { space in
        SpaceTabItem(space: space, isSelected: space.id == appState.selectedClipSpace.id)
      }
    }
    .padding(4)
    .frame(maxHeight: 36, alignment: .leading)
    .glassEffect(.regular, in: .capsule)
  }
}

private struct SpaceTabItem: View {
  let space: ClipSpace
  let isSelected: Bool
  @Environment(AppState.self) private var appState
  @State private var isHovered = false
  @State private var isEditing = false
  @State private var isShowEmojiPicker = false
  @State private var newName = ""
  @FocusState private var isTextFieldFocused: Bool
  @State private var isContextMenuOpen = false

  var body: some View {
    HStack(spacing: 4) {
      if space.iconType == .symbol {
        Image(systemName: space.icon)
          .foregroundColor(.primary)
          .font(.system(size: 12, weight: .medium))
      } else {
        Text(space.icon.isEmpty ? "🔵" : space.icon)
          .foregroundColor(.primary)
          .font(.system(size: 12, weight: .medium))
      }
      if isEditing {
        TextField("Space name", text: $newName)
          .textFieldStyle(.plain)
          .focused($isTextFieldFocused)
          .font(.system(size: 12, weight: .medium))
          .onSubmit {
            saveName()
          }
          .onChange(of: isTextFieldFocused) { _, focused in
            if !focused {
              saveName()
            }
          }
      } else {
        Text(space.name)
          .foregroundColor(.primary)
          .font(.system(size: 12, weight: .medium))
      }
    }
    .padding(.horizontal, 8)
    .frame(maxHeight: .infinity)
    .background(
      isSelected
        ? Color.primary.opacity(0.12)
        : (isHovered ? Color.primary.opacity(0.06) : .clear)
    )
    .cornerRadius(99)
    .contentShape(.capsule)
    .onHover { hovering in
      isHovered = hovering
    }
    .contextMenu {
      SpaceTabItemContextMenu(space: space) {
        isShowEmojiPicker = true
      }
    }
    .popover(
      isPresented: $isShowEmojiPicker,
      attachmentAnchor: .rect(.bounds),
      arrowEdge: .bottom
    ) {
      EmojiPickerView { emoji in
        isShowEmojiPicker = false
        updateIcon(with: emoji)
      }
      .frame(width: 318, height: 460)
    }
    .onTapGesture {
      if appState.selectedClipSpace.id == space.id {
        // TODO: scroll to top
      } else {
        appState.selectClipSpace(space)
      }
      appState.exitSearchMode()
    }
  }

  private func saveName() {
    isEditing = false
    guard !newName.isEmpty else {
      return
    }
    space.name = newName
    Services.shared.clipSpaceStorageService.updateSpace(space: space)
  }

  private func updateIcon(with emoji: String) {
    space.icon = emoji
    space.iconType = .emoji
    Services.shared.clipSpaceStorageService.updateSpace(space: space)
  }
}

private struct SpaceTabItemContextMenu: View {
  let space: ClipSpace
  let onPickIcon: () -> Void
  @Environment(AppState.self) private var appState

  var body: some View {
    Group {
      Divider()
      Button("Rename") {}
      Button("Pick icon") { onPickIcon() }
      Divider()
      Button(role: .destructive) {
        Services.shared.clipSpaceStorageService.deleteSpace(space: space)
        if space.id == appState.selectedClipSpace.id {
          appState.selectClipSpace(historyClipSpace)
        }
      } label: {
        Text("Delete")
      }
    }
  }
}
