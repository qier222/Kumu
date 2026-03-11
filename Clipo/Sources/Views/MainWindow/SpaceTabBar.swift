import KeyboardShortcuts
import Logging
import SwiftData
import SwiftUI

public struct SpaceTabBar: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipSpace.createdAt, order: .forward) private var availableSpaces: [ClipSpace]
  @Environment(AppState.self) private var appState
  @State private var editingSpaceId: UUID?
  @State private var observationTokens: [NotificationObserverToken] = []
  private let logger = Logger(label: "com.getclipo.space-tab-bar")

  public var body: some View {
    HStack {
      HStack {
        SpaceTabItem(
          space: historyClipSpace,
          isSelected: appState.selectedClipSpace.id == historyClipSpace.id
            && appState.searchQuery.isEmpty,
          editingSpaceId: editingSpaceId,
          onEditingIdChanged: { newEditingId in
            editingSpaceId = newEditingId
          })
        ForEach(availableSpaces, id: \.id) { space in
          SpaceTabItem(
            space: space,
            isSelected: space.id == appState.selectedClipSpace.id,
            editingSpaceId: editingSpaceId,
            onEditingIdChanged: { newEditingId in
              editingSpaceId = newEditingId
            })
        }
      }
      .padding(4)
      .frame(maxHeight: 36, alignment: .leading)
      .glassEffect(.regular, in: .capsule)

      NewSpaceButton(onSpaceCreated: { newSpaceID in
        Task { @MainActor in
          guard let newSpace = await fetchSpaceAfterInsert(id: newSpaceID) else { return }
          appState.selectClipSpace(newSpace)
          editingSpaceId = newSpace.id
        }
      })
    }
    .frame(width: .infinity, alignment: .leading)
    .onAppear {
      setupNotificationObservers()
    }
    .onDisappear {
      cleanupNotificationObservers()
    }
  }

  private func setupNotificationObservers() {
    let tokenHidden = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.MainWindowHidden.self,
      queue: .main
    ) { _ in
      editingSpaceId = nil
    }
    observationTokens.append(tokenHidden)

    let tokenNext = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.SelectNextSpace.self,
      queue: .main
    ) { _ in
      selectNextSpace()
    }
    observationTokens.append(tokenNext)

    let tokenPrev = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.SelectPreviousSpace.self,
      queue: .main
    ) { _ in
      selectPreviousSpace()
    }
    observationTokens.append(tokenPrev)
  }

  private func cleanupNotificationObservers() {
    observationTokens.forEach { $0.remove() }
    observationTokens.removeAll()
  }

  private func orderedSpaces() -> [ClipSpace] {
    var list: [ClipSpace] = [historyClipSpace]
    list.append(contentsOf: availableSpaces)
    return list
  }

  private func selectNextSpace() {
    let spaces = orderedSpaces()
    guard !spaces.isEmpty else { return }
    let currentId = appState.selectedClipSpace.id
    let currentIndex = spaces.firstIndex(where: { $0.id == currentId }) ?? 0
    let nextIndex = (currentIndex + 1) % spaces.count
    let target = spaces[nextIndex]
    appState.selectClipSpace(target)
    appState.exitSearchMode()
  }

  private func selectPreviousSpace() {
    let spaces = orderedSpaces()
    guard !spaces.isEmpty else { return }
    let currentId = appState.selectedClipSpace.id
    let currentIndex = spaces.firstIndex(where: { $0.id == currentId }) ?? 0
    let prevIndex = (currentIndex - 1 + spaces.count) % spaces.count
    let target = spaces[prevIndex]
    appState.selectClipSpace(target)
    appState.exitSearchMode()
  }

  @MainActor
  private func fetchSpaceAfterInsert(id: UUID) async -> ClipSpace? {
    let descriptor = FetchDescriptor<ClipSpace>(
      predicate: #Predicate { $0.id == id }
    )
    for _ in 0..<10 {
      if let space = try? modelContext.fetch(descriptor).first {
        return space
      }
      try? await Task.sleep(for: .milliseconds(50))
    }
    return nil
  }
}

private struct SpaceTabItem: View {
  let space: ClipSpace
  let isSelected: Bool
  let editingSpaceId: UUID?
  let onEditingIdChanged: (UUID?) -> Void
  @Environment(AppState.self) private var appState
  @State private var isHovered = false
  @State private var isContextMenuOpen = false
  @State private var isShowEmojiPicker = false
  @State private var lastClickAt: Date?
  @State private var lastClickLocation: CGPoint?

  private var isEditing: Bool {
    editingSpaceId == space.id
  }

  var body: some View {
    HStack(spacing: 4) {
      SpaceIconView(space: space, isShowEmojiPicker: $isShowEmojiPicker, isEditing: isEditing)
        .frame(width: 20, height: 20)
        .layoutPriority(1)
      SpaceNameView(
        space: space, isEditing: isEditing, onEditingIdChanged: onEditingIdChanged
      )
      .layoutPriority(0)
    }
    .padding(.leading, 6)
    .padding(.trailing, isEditing ? 6 : 8)
    .frame(maxHeight: .infinity)
    .background(
      isSelected
        ? Color.primary.opacity(0.12)
        : (isHovered ? Color.primary.opacity(0.06) : .clear)
    )
    .cornerRadius(99)
    .contentShape(.capsule)
    .overlay(
      Group {
        if editingSpaceId == space.id {
          RoundedRectangle(cornerRadius: 99)
            .stroke(Color.accentColor, lineWidth: 2)
        }
      }
    )
    .onHover { hovering in
      isHovered = hovering
    }
    .contextMenu {
      SpaceTabItemContextMenu(
        space: space,
        onRename: onRename,
        onChooseEmoji: {
          isShowEmojiPicker = true
        }
      )
    }
    .gesture(
      DragGesture(minimumDistance: 0, coordinateSpace: .local)
        .onEnded { value in
          let now = Date()
          let location = value.location
          let iconHitWidth: CGFloat = 28
          let isClickOnEmoji = location.x <= iconHitWidth

          let isEditing = editingSpaceId == space.id

          if isEditing {
            // 编辑模式下，点击表情打开表情选择器
            if isClickOnEmoji {
              isShowEmojiPicker = true
            }
            lastClickAt = now
            lastClickLocation = location
            return
          }

          // 单击：立即执行切换 space
          if appState.selectedClipSpace.id != space.id {
            appState.selectClipSpace(space)
          } else {
            let clipRecordListScrollToTop = Notifications.ClipRecordListScrollToTop()
            NotificationCenter.default.post(clipRecordListScrollToTop, subject: nil)
          }
          appState.exitSearchMode()

          // 手动判断双击（时间与位置阈值）
          var isDoubleClick = false
          if let lastAt = lastClickAt, let lastLoc = lastClickLocation {
            if now.timeIntervalSince(lastAt) <= 0.3 {
              let dx = location.x - lastLoc.x
              let dy = location.y - lastLoc.y
              if (dx * dx + dy * dy) <= (6 * 6) {
                isDoubleClick = true
              }
            }
          }

          // 双击重命名或打开表情选择器
          if isDoubleClick && space.id != historyClipSpace.id {
            if isClickOnEmoji {
              isShowEmojiPicker = true
            } else {
              // 双击重命名
              onRename()
            }
          }

          lastClickAt = now
          lastClickLocation = location
        }
    )
  }

  private func onRename() {
    withAnimation(.easeInOut(duration: 0.2)) {
      // 如果当前已经有其他 space 在编辑，先退出编辑模式
      if editingSpaceId != nil && editingSpaceId != space.id {
        onEditingIdChanged(nil)
        // 延迟一点再开始编辑新的 space，确保动画完成
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
          withAnimation(.easeInOut(duration: 0.2)) {
            onEditingIdChanged(space.id)
          }
        }
      } else {
        onEditingIdChanged(space.id)
      }
    }
  }
}

private struct SpaceNameView: View {
  let space: ClipSpace
  let isEditing: Bool
  let onEditingIdChanged: (UUID?) -> Void
  @State private var newName: String = ""
  @FocusState private var isTextFieldFocused: Bool

  var body: some View {
    HStack(spacing: 2) {
      Group {
        if isEditing {
          TextField(String(localized: "general.name"), text: $newName)
            .textFieldStyle(.plain)
            .focused($isTextFieldFocused)
            .font(.system(size: 12, weight: .medium))
            .frame(maxWidth: 192)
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
        } else {
          Text(space.name)
            .foregroundColor(.primary)
            .lineLimit(1)
            .font(.system(size: 12, weight: .medium))
        }
      }

      if isEditing {
        Button(
          action: {
            saveName()
          },
          label: {
            Image(systemName: "checkmark")
              .font(.system(size: 10, weight: .medium))
              .foregroundColor(.white)
          }
        )
        .buttonStyle(.plain)
        .frame(width: 16, height: 16)
        .background(Color.accentColor)
        .clipShape(.circle)
        .transition(.scale.combined(with: .opacity))
      }
    }
    .onChange(of: isEditing) { _, newValue in
      if newValue {
        startEditing()
      } else {
        saveName()
      }
    }
    .onAppear {
      // 如果初始化时就已经是编辑状态，需要立即开始编辑
      if isEditing {
        startEditing()
      }
    }
  }

  private func startEditing() {
    newName = space.name
    // 使用 Task 确保在下一个 runloop 中设置聚焦，避免与动画冲突
    Task { @MainActor in
      isTextFieldFocused = true
    }
  }

  private func saveName() {
    withAnimation(.easeInOut(duration: 0.2)) {
      onEditingIdChanged(nil)
      guard !newName.isEmpty else {
        return
      }
      let spaceID = space.id
      let updatedName = newName
      Task {
        await Services.shared.clipSpaceStorageService.updateSpace(id: spaceID, name: updatedName)
      }
    }
  }

  private func cancelEditing() {
    withAnimation(.easeInOut(duration: 0.2)) {
      onEditingIdChanged(nil)
      newName = space.name
    }
  }
}

private struct SpaceIconView: View {
  let space: ClipSpace
  @Binding var isShowEmojiPicker: Bool
  let isEditing: Bool
  @Environment(AppState.self) private var appState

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
    .contentShape(Rectangle())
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
    let spaceID = space.id
    Task {
      await Services.shared.clipSpaceStorageService.updateSpace(
        id: spaceID,
        icon: emoji,
        iconType: .emoji
      )
    }
  }
}

private struct SpaceTabItemContextMenu: View {
  let space: ClipSpace
  let onRename: () -> Void
  let onChooseEmoji: () -> Void
  @Environment(AppState.self) private var appState

  var body: some View {
    Group {
      if space.id == historyClipSpace.id {
        Button(String(localized: "menu.erase_history")) {
          // TODO: 清空剪贴板历史记录前需要用户确认
          Task {
            await Services.shared.clipRecordStorageService.eraseHistory()
          }
        }
      } else {
        Divider()
        Button(String(localized: "menu.rename")) { onRename() }
        Button(String(localized: "menu.change_emoji")) { onChooseEmoji() }
        Divider()
        Button(role: .destructive) {
          let spaceID = space.id
          Task {
            await Services.shared.clipSpaceStorageService.deleteSpace(id: spaceID)
          }
          if space.id == appState.selectedClipSpace.id {
            appState.selectClipSpace(historyClipSpace)
          }
        } label: {
          Text(String(localized: "menu.delete"))
        }
      }
    }
  }
}

private struct NewSpaceButton: View {
  let onSpaceCreated: (UUID) -> Void

  public var body: some View {
    Button(
      action: {
        Task {
          guard let newSpaceID = await Services.shared.clipSpaceStorageService.createSpace() else {
            return
          }
          await MainActor.run {
            withAnimation(.easeInOut(duration: 0.2)) {
              onSpaceCreated(newSpaceID)
            }
          }
        }
      },
      label: {
        Image(systemName: "plus")
          .foregroundColor(.primary)
          .font(.system(size: 13, weight: .semibold))
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
      }
    )
    .buttonBorderShape(.circle)
    .buttonStyle(.glass)
    .frame(width: 36, height: 36, alignment: .center)
  }
}
