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
  @State private var isContextMenuOpen = false
  @State private var isEditing = false
  @State private var isShowEmojiPicker = false

  var body: some View {
    HStack(spacing: 4) {
      SpaceIconView(space: space, isShowEmojiPicker: $isShowEmojiPicker)
      SpaceNameView(space: space, isEditing: $isEditing)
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
      SpaceTabItemContextMenu(
        space: space,
        onRename: {
          isEditing = true
        },
        onChooseEmoji: {
          isShowEmojiPicker = true
        }
      )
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
}

private struct SpaceNameView: View {
  let space: ClipSpace
  @Binding var isEditing: Bool
  @State private var newName: String = ""
  @FocusState private var isTextFieldFocused: Bool
  @State private var didCancelEditing = false

  var body: some View {
    Group {
      if isEditing {
        TextField("Space name", text: $newName)
          .textFieldStyle(.plain)
          .focused($isTextFieldFocused)
          .font(.system(size: 12, weight: .medium))
          .fixedSize(horizontal: true, vertical: false)
          .onSubmit {
            saveName()
          }
          .onKeyPress(.return) {
            saveName()
            return .handled
          }
          .onKeyPress(.escape) {
            cancelEditing()
            return .handled
          }
          .onChange(of: isTextFieldFocused) { _, focused in
            if !focused {
              if didCancelEditing {
                didCancelEditing = false
                return
              }
              saveName()
            }
          }
      } else {
        Text(space.name)
          .foregroundColor(.primary)
          .font(.system(size: 12, weight: .medium))
      }
    }
    .onChange(of: isEditing) { _, newValue in
      if newValue {
        onEditingChanged()
      }
    }
  }

  private func startEditing() {
    newName = space.name
    isEditing = true
    DispatchQueue.main.async {
      isTextFieldFocused = true
    }
  }

  private func onEditingChanged() {
    if isEditing {
      newName = space.name
      DispatchQueue.main.async {
        isTextFieldFocused = true
      }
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

  private func cancelEditing() {
    didCancelEditing = true
    isEditing = false
    // No save; keep original name. Reset temp name for next time.
    newName = space.name
  }
}

private struct SpaceIconView: View {
  let space: ClipSpace
  @Binding var isShowEmojiPicker: Bool

  var body: some View {
    Group {
      if space.iconType == .symbol {
        Image(systemName: space.icon)
          .foregroundColor(.primary)
          .font(.system(size: 12, weight: .medium))
      } else {
        Text(space.icon.isEmpty ? "🔵" : space.icon)
          .foregroundColor(.primary)
          .font(.system(size: 12, weight: .medium))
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
  }

  private func updateIcon(with emoji: String) {
    space.icon = emoji
    space.iconType = .emoji
    Services.shared.clipSpaceStorageService.updateSpace(space: space)
  }
}

private struct SpaceTabItemContextMenu: View {
  let space: ClipSpace
  let onRename: () -> Void
  let onChooseEmoji: () -> Void
  @Environment(AppState.self) private var appState

  var body: some View {
    Group {
      Divider()
      Button("Rename") { onRename() }
      Button("Change Emoji") { onChooseEmoji() }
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
