import AppKit
import SwiftData
import SwiftUI
import Logging
import UniformTypeIdentifiers

private enum SpaceTabBarMetrics {
  static let coordinateSpace = "SpaceTabBarCoordinateSpace"  // 拖拽与几何测量共用的坐标空间名称
  static let stackSpacing: CGFloat = 4  // Space 在正常状态下的基础间距
  static let slotHitWidth: CGFloat = 52  // slot 命中区域的最小宽度
  static let slotHitHeight: CGFloat = 36  // slot 命中区域的最小高度
  static let reorderAnimationDuration = 0.12  // Space 重排动画时长
  static let showsDebugSlotOverlay = false  // 是否显示调试用的 slot overlay
  // 应用内拖拽兜底 ID 的有效窗口
  static let clipRecordDragFallbackMaxAge = AppState.clipRecordDragFallbackMaxAge
  static let clipRecordDropTypes: [UTType] = [
    ClipRecordInternalDrag.recordType,
    .plainText,
    .url,
    .rtf,
    .html,
    .image,
    .fileURL,
  ]
}

public struct SpaceTabBar: View {
  // 当前视图使用的 SwiftData 上下文
  @Environment(\.modelContext) private var modelContext
  @ObservedObject private var l10n = L10n.shared
  // 按持久化顺序读取的自定义 Space 列表
  @Query(
    sort: [
      SortDescriptor(\ClipSpace.sortOrder, order: .forward),
      SortDescriptor(\ClipSpace.createdAt, order: .forward),
    ]
  ) private var availableSpaces: [ClipSpace]
  // 全局应用状态，用于切换 Space 和退出搜索模式
  @Environment(AppState.self) private var appState
  // 当前处于编辑态的 Space ID
  @State private var editingSpaceId: UUID?
  // 当前实际渲染顺序，拖拽时会先在内存中重排
  @State private var displayedSpaces: [ClipSpace] = []
  // 当前正在拖拽的 Space 状态
  @State private var draggedSpace: DraggedSpaceState?
  // 每个 Space tab 在坐标空间里的 frame 缓存
  @State private var itemFrames: [UUID: CGRect] = [:]
  // 拖拽结束后的短暂点击抑制，避免误触切换
  @State private var suppressTapAfterDrag = false
  // 监听主窗口显示/快捷键切换的通知 token
  @State private var observationTokens: [NotificationObserverToken] = []

  // 当前是否处于拖拽流程中
  private var isDragging: Bool {
    draggedSpace != nil
  }

  public var body: some View {
    // 拖拽时会先把被拖动的 Space 从主列表里排除掉
    let visibleSpaces = visibleSpacesExcludingDragged()
    // 将几何计算集中到独立 helper，避免 body 里堆积计算细节
    let dragLayout = makeDragLayout(with: visibleSpaces)

    HStack {
      HStack(spacing: SpaceTabBarMetrics.stackSpacing) {
        measuredTabItem(
          space: historyClipSpace,
          isSelected: appState.selectedClipSpace.id == historyClipSpace.id
            && appState.searchQuery.isEmpty
        )

        ForEach(Array(visibleSpaces.enumerated()), id: \.element.id) { index, space in
          if draggedSpace?.placeholderIndex == index {
            DraggedSpacePlaceholder(space: draggedSpace)
          }

          measuredTabItem(
            space: space,
            isSelected: space.id == appState.selectedClipSpace.id
          )
        }

        if draggedSpace?.placeholderIndex == visibleSpaces.count {
          DraggedSpacePlaceholder(space: draggedSpace)
        }
      }
      .animation(
        .easeInOut(duration: SpaceTabBarMetrics.reorderAnimationDuration),
        value: draggedSpace?.placeholderIndex
      )
      .animation(
        .easeInOut(duration: SpaceTabBarMetrics.reorderAnimationDuration),
        value: displayedSpaces.map(\.id)
      )
      .coordinateSpace(name: SpaceTabBarMetrics.coordinateSpace)
      .onPreferenceChange(SpaceTabItemFramePreferenceKey.self) { frames in
        itemFrames.merge(frames) { _, new in new }
      }
      .simultaneousGesture(reorderGesture())
      .overlay(alignment: .topLeading) {
        ZStack(alignment: .topLeading) {
          if SpaceTabBarMetrics.showsDebugSlotOverlay, draggedSpace != nil {
            SpaceSlotOverlayLayer(
              frames: dragLayout.expandedSlotFrames(),
              activeIndex: draggedSpace?.placeholderIndex
            )
            .allowsHitTesting(false)
          }

          dragPreview
        }
      }
      .padding(4)
      .frame(maxHeight: 36, alignment: .leading)
      .background {
        // 玻璃层独立为背景，避免命中测试拦截 drop 事件
        Color.clear
          .glassEffect(.regular, in: .capsule)
          .allowsHitTesting(false)
      }

      NewSpaceButton(onSpaceCreated: { newSpaceID in
        Task { @MainActor in
          guard let newSpace = await fetchSpaceAfterInsert(id: newSpaceID) else { return }
          appState.selectClipSpace(newSpace)
          editingSpaceId = newSpace.id
        }
      })
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .onAppear {
      syncDisplayedSpaces()
      Task {
        await Services.shared.clipSpaceStorageService.normalizeSpaceSortOrders()
      }
      setupNotificationObservers()
    }
    .onChange(of: availableSpaces.map(\.id)) { _, _ in
      syncDisplayedSpaces()
    }
    .onDisappear {
      cleanupNotificationObservers()
    }
  }

  @ViewBuilder
  private var dragPreview: some View {
    if let draggedSpace,
      // 当前正在被渲染为浮动预览的 Space
      let space = displayedSpaces.first(where: { $0.id == draggedSpace.id })
    {
      SpaceTabItem(
        space: space,
        isSelected: appState.selectedClipSpace.id == space.id,
        editingSpaceId: editingSpaceId,
        isReorderPreview: true,
        showsHoverBackground: false,
        suppressTapAfterDrag: true,
        onEditingIdChanged: { _ in }
      )
      .frame(width: draggedSpace.frame.width, height: draggedSpace.frame.height)
      .offset(
        x: draggedSpace.frame.minX + draggedSpace.translation.width,
        y: draggedSpace.frame.minY + draggedSpace.translation.height
      )
      .allowsHitTesting(false)
      .zIndex(10)
    }
  }

  private func measuredTabItem(space: ClipSpace, isSelected: Bool) -> some View {
    SpaceTabItem(
      space: space,
      isSelected: isSelected,
      editingSpaceId: editingSpaceId,
      isReorderPreview: false,
      showsHoverBackground: !isDragging,
      suppressTapAfterDrag: suppressTapAfterDrag,
      onEditingIdChanged: { newEditingId in
        editingSpaceId = newEditingId
      }
    )
    .background(
      SpaceTabItemFrameReporter(spaceID: space.id)
    )
  }

  private func setupNotificationObservers() {
    // 主窗口关闭时结束编辑态
    let tokenHidden = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.MainWindowHidden.self,
      queue: .main
    ) { _ in
      editingSpaceId = nil
    }
    observationTokens.append(tokenHidden)

    // 监听下一个 Space 的快捷键通知
    let tokenNext = NotificationCenter.default.addObserver(
      of: nil,
      for: Notifications.SelectNextSpace.self,
      queue: .main
    ) { _ in
      selectNextSpace()
    }
    observationTokens.append(tokenNext)

    // 监听上一个 Space 的快捷键通知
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

  private func syncDisplayedSpaces() {
    guard draggedSpace == nil else { return }
    // 仅在非拖拽状态下同步查询结果，避免覆盖拖拽中的临时顺序
    displayedSpaces = availableSpaces
  }

  private func visibleSpacesExcludingDragged() -> [ClipSpace] {
    guard let draggedSpace else { return displayedSpaces }
    // 真实布局中临时移除被拖拽的 Space，由占位符补齐宽度
    return displayedSpaces.filter { $0.id != draggedSpace.id }
  }

  private func makeDragLayout(with visibleSpaces: [ClipSpace]? = nil) -> SpaceTabDragLayout {
    SpaceTabDragLayout(
      visibleSpaces: visibleSpaces ?? visibleSpacesExcludingDragged(),
      itemFrames: itemFrames,
      draggedSpace: draggedSpace
    )
  }

  private func reorderGesture() -> some Gesture {
    DragGesture(minimumDistance: 4, coordinateSpace: .named(SpaceTabBarMetrics.coordinateSpace))
      .onChanged { value in
        handleDragChanged(value: value)
      }
      .onEnded { _ in
        handleDragEnded()
      }
  }

  private func handleDragChanged(value: DragGesture.Value) {
    // 当前帧的 slot/命中计算上下文
    let dragLayout = makeDragLayout()

    if draggedSpace == nil {
      // 起拖时命中的 Space
      guard let candidate = dragLayout.space(at: value.startLocation, among: displayedSpaces),
        // 被拖动 Space 的原始 frame
        let frame = itemFrames[candidate.id],
        // 被拖动 Space 在当前顺序里的原始下标
        let currentIndex = displayedSpaces.firstIndex(where: { $0.id == candidate.id })
      else {
        return
      }

      suppressTapAfterDrag = true
      draggedSpace = DraggedSpaceState(
        id: candidate.id,
        frame: frame,
        translation: value.translation,
        placeholderIndex: currentIndex
      )
      return
    }

    guard var draggedSpace else { return }
    // 更新浮动预览的位置
    draggedSpace.translation = value.translation
    // 根据当前鼠标位置更新目标 slot
    if let activeSlotIndex = dragLayout.slotIndex(at: value.location) {
      draggedSpace.placeholderIndex = activeSlotIndex
    }
    self.draggedSpace = draggedSpace
  }

  private func handleDragEnded() {
    guard let draggedSpace else {
      releaseTapSuppression()
      return
    }

    // 拖拽结束后生成新的顺序
    let orderedIDs = commitDrag(
      spaceID: draggedSpace.id, targetIndex: draggedSpace.placeholderIndex)
    self.draggedSpace = nil

    if let orderedIDs {
      Task {
        await Services.shared.clipSpaceStorageService.reorderSpaces(idsInOrder: orderedIDs)
      }
    }

    releaseTapSuppression()
  }

  private func commitDrag(spaceID: UUID, targetIndex: Int) -> [UUID]? {
    // 被拖拽 Space 在当前列表中的原始位置
    guard let fromIndex = displayedSpaces.firstIndex(where: { $0.id == spaceID }) else {
      return nil
    }

    // 当前可变顺序副本
    var spaces = displayedSpaces
    // 暂存被拖拽的 Space
    let dragged = spaces.remove(at: fromIndex)
    // 目标插入位置，需要限制在有效范围内
    let destination = min(max(targetIndex, 0), spaces.count)
    spaces.insert(dragged, at: destination)

    guard spaces.map(\.id) != displayedSpaces.map(\.id) else {
      return nil
    }

    withAnimation(.easeInOut(duration: SpaceTabBarMetrics.reorderAnimationDuration)) {
      displayedSpaces = spaces
    }
    return spaces.map(\.id)
  }

  private func releaseTapSuppression() {
    // 给拖拽结束留一点缓冲，避免立刻触发点击
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
      suppressTapAfterDrag = false
    }
  }

  private func orderedSpaces() -> [ClipSpace] {
    // 快捷键切换时需要把历史 Space 放在第一个
    var list: [ClipSpace] = [historyClipSpace]
    list.append(contentsOf: displayedSpaces)
    return list
  }

  private func selectNextSpace() {
    // 当前可循环切换的 Space 列表
    let spaces = orderedSpaces()
    guard !spaces.isEmpty else { return }
    // 当前选中 Space 的 ID
    let currentId = appState.selectedClipSpace.id
    // 当前选中 Space 在列表中的位置
    let currentIndex = spaces.firstIndex(where: { $0.id == currentId }) ?? 0
    // 下一个目标位置，超出后循环回到头部
    let nextIndex = (currentIndex + 1) % spaces.count
    // 实际要切换到的目标 Space
    let target = spaces[nextIndex]
    appState.selectClipSpace(target)
    appState.exitSearchMode()
  }

  private func selectPreviousSpace() {
    // 当前可循环切换的 Space 列表
    let spaces = orderedSpaces()
    guard !spaces.isEmpty else { return }
    // 当前选中 Space 的 ID
    let currentId = appState.selectedClipSpace.id
    // 当前选中 Space 在列表中的位置
    let currentIndex = spaces.firstIndex(where: { $0.id == currentId }) ?? 0
    // 上一个目标位置，超出后循环到尾部
    let prevIndex = (currentIndex - 1 + spaces.count) % spaces.count
    // 实际要切换到的目标 Space
    let target = spaces[prevIndex]
    appState.selectClipSpace(target)
    appState.exitSearchMode()
  }

  @MainActor
  private func fetchSpaceAfterInsert(id: UUID) async -> ClipSpace? {
    // 新建后用于重试查询的 fetch 描述符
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

private struct DraggedSpaceState {
  // 被拖拽 Space 的 ID
  let id: UUID
  // 被拖拽 Space 起拖时的原始 frame
  let frame: CGRect
  // 当前相对原始位置的位移
  var translation: CGSize
  // 当前命中的占位 slot 下标
  var placeholderIndex: Int
}

private struct DraggedSpacePlaceholder: View {
  // 被拖拽 Space 的几何信息，用于在真实布局中保留宽度
  let space: DraggedSpaceState?

  var body: some View {
    Color.clear
      .frame(
        width: space?.frame.width ?? 0,
        height: space?.frame.height ?? 0
      )
  }
}

private struct SpaceTabDragLayout {
  // 当前参与布局的可见 Space 列表
  let visibleSpaces: [ClipSpace]
  // 所有 tab 的 frame 缓存
  let itemFrames: [UUID: CGRect]
  // 当前拖拽态，用于判断 placeholder 位置
  let draggedSpace: DraggedSpaceState?

  func space(at location: CGPoint, among spaces: [ClipSpace]) -> ClipSpace? {
    // 鼠标起点命中的候选 Space
    let matchedSpaces = spaces.filter { space in
      guard space.id != historyClipSpace.id,
        let frame = itemFrames[space.id]
      else {
        return false
      }
      return frame.contains(location)
    }

    guard !matchedSpaces.isEmpty else { return nil }

    // 命中多个 frame 时，选择最靠左的那个
    return matchedSpaces.min { lhs, rhs in
      guard let lhsFrame = itemFrames[lhs.id], let rhsFrame = itemFrames[rhs.id] else {
        return false
      }
      return lhsFrame.minX < rhsFrame.minX
    }
  }

  func slotIndex(at location: CGPoint) -> Int? {
    // 命中的 slot 以及与中心点的距离
    expandedSlotFrames()
      .compactMap { index, frame -> (Int, CGFloat)? in
        guard frame.contains(location) else { return nil }
        return (index, abs(frame.midX - location.x))
      }
      .min { $0.1 < $1.1 }?
      .0
  }

  func expandedSlotFrames() -> [Int: CGRect] {
    // 计算后返回的 slot frame 集合
    var result: [Int: CGRect] = [:]
    // 历史 Space 的 frame，用作最左侧 slot 的参考
    let historyFrame = itemFrames[historyClipSpace.id]

    for index in 0...visibleSpaces.count {
      // 当前 slot 的基础 frame
      guard let baseFrame = baseSlotFrame(at: index, historyFrame: historyFrame) else {
        continue
      }

      // 扩大后的命中宽度
      let width = max(baseFrame.width, SpaceTabBarMetrics.slotHitWidth)
      // 扩大后的命中高度
      let height = max(baseFrame.height, SpaceTabBarMetrics.slotHitHeight)
      result[index] = CGRect(
        x: baseFrame.midX - width / 2,
        y: baseFrame.midY - height / 2,
        width: width,
        height: height
      )
    }

    return result
  }

  private func baseSlotFrame(at index: Int, historyFrame: CGRect?) -> CGRect? {
    if index == 0 {
      return leadingSlotFrame(historyFrame: historyFrame)
    }

    if index == visibleSpaces.count {
      return trailingSlotFrame(historyFrame: historyFrame)
    }

    // slot 左侧的相邻 Space
    let previous = visibleSpaces[index - 1]
    // slot 右侧的相邻 Space
    let next = visibleSpaces[index]
    guard let previousFrame = itemFrames[previous.id],
      let nextFrame = itemFrames[next.id]
    else {
      return nil
    }

    return CGRect(
      x: previousFrame.maxX,
      y: min(previousFrame.minY, nextFrame.minY),
      width: max(nextFrame.minX - previousFrame.maxX, 0),
      height: max(previousFrame.height, nextFrame.height)
    )
  }

  private func leadingSlotFrame(historyFrame: CGRect?) -> CGRect? {
    guard let historyFrame else { return nil }

    // 第一个自定义 Space 的 frame
    if let first = visibleSpaces.first, let firstFrame = itemFrames[first.id] {
      return CGRect(
        x: historyFrame.maxX,
        y: min(historyFrame.minY, firstFrame.minY),
        width: max(firstFrame.minX - historyFrame.maxX, 0),
        height: max(historyFrame.height, firstFrame.height)
      )
    }

    return CGRect(
      x: historyFrame.maxX,
      y: historyFrame.minY,
      width: placeholderAwareSpacing(for: 0),
      height: historyFrame.height
    )
  }

  private func trailingSlotFrame(historyFrame: CGRect?) -> CGRect? {
    // 最后一个可见 Space 的 frame
    guard let last = visibleSpaces.last, let lastFrame = itemFrames[last.id] else {
      guard let historyFrame else { return nil }
      return CGRect(
        x: historyFrame.maxX,
        y: historyFrame.minY,
        width: placeholderAwareSpacing(for: 0),
        height: historyFrame.height
      )
    }

    return CGRect(
      x: lastFrame.maxX,
      y: lastFrame.minY,
      width: placeholderAwareSpacing(for: visibleSpaces.count),
      height: lastFrame.height
    )
  }

  private func placeholderAwareSpacing(for index: Int) -> CGFloat {
    // 如果当前 slot 正好是 placeholder 所在位置，就要把被拖拽 Space 的宽度算进去
    if draggedSpace?.placeholderIndex == index {
      return (draggedSpace?.frame.width ?? 0) + SpaceTabBarMetrics.stackSpacing
    }
    return SpaceTabBarMetrics.stackSpacing
  }
}

private struct SpaceSlotOverlayLayer: View {
  // 每个 slot 的调试绘制 frame
  let frames: [Int: CGRect]
  // 当前命中的 slot 下标
  let activeIndex: Int?

  var body: some View {
    ForEach(frames.keys.sorted(), id: \.self) { index in
      if let frame = frames[index] {
        RoundedRectangle(cornerRadius: 6)
          .fill(Color.red.opacity(activeIndex == index ? 0.28 : 0.18))
          .frame(width: frame.width, height: frame.height)
          .offset(x: frame.minX, y: frame.minY)
      }
    }
  }
}

private struct SpaceTabItemFrameReporter: View {
  // 当前上报 frame 的 Space ID
  let spaceID: UUID

  var body: some View {
    GeometryReader { proxy in
      Color.clear.preference(
        key: SpaceTabItemFramePreferenceKey.self,
        value: [spaceID: proxy.frame(in: .named(SpaceTabBarMetrics.coordinateSpace))]
      )
    }
  }
}

private struct SpaceTabItemFramePreferenceKey: PreferenceKey {
  // 所有 Space frame 的默认缓存值
  static var defaultValue: [UUID: CGRect] = [:]

  static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
    value.merge(nextValue()) { _, new in new }
  }
}

private struct SpaceTabItem: View {
  // 当前 tab 对应的 Space
  let space: ClipSpace
  // 当前 tab 是否为选中态
  let isSelected: Bool
  // 当前全局编辑态对应的 Space ID
  let editingSpaceId: UUID?
  // 当前 tab 是否是浮动拖拽预览
  let isReorderPreview: Bool
  // 当前 tab 是否允许显示 hover 背景
  let showsHoverBackground: Bool
  // 当前 tab 是否应忽略点击逻辑
  let suppressTapAfterDrag: Bool
  // 通知父视图切换编辑态
  let onEditingIdChanged: (UUID?) -> Void
  // 全局应用状态，用于切换 Space 和退出搜索模式
  @Environment(AppState.self) private var appState
  // 当前鼠标是否悬停在 tab 上
  @State private var isHovered = false
  // 表情选择器是否打开
  @State private var isShowEmojiPicker = false
  // 上一次点击发生的时间
  @State private var lastClickAt: Date?
  // 上一次点击发生的位置
  @State private var lastClickLocation: CGPoint?
  // 当前是否有卡片拖拽悬停在该 Space 上
  @State private var isDropTargeted = false
  // Space 拖放调试日志
  private let logger = Logger(label: Constants.loggerLabel("space-tab-item"))

  // 当前 tab 是否处于重命名编辑态
  private var isEditing: Bool {
    editingSpaceId == space.id
  }

  var body: some View {
    HStack(spacing: 4) {
      SpaceIconView(
        space: space,
        isSelected: isSelected || isEditing,
        isHovered: showsHoverBackground && isHovered,
        isShowEmojiPicker: $isShowEmojiPicker
      )
        .frame(width: 20, height: 20)
        .layoutPriority(1)
      SpaceNameView(
        space: space,
        isSelected: isSelected,
        isHovered: showsHoverBackground && isHovered,
        isEditing: isEditing,
        isEmojiPickerPresented: isShowEmojiPicker,
        onEditingIdChanged: onEditingIdChanged
      )
      .layoutPriority(0)
    }
    .padding(.leading, 6)
    .padding(.trailing, isEditing ? 6 : 8)
    .frame(maxHeight: .infinity)
    .background(
      isReorderPreview
        ? .clear
        : isSelected
          ? Color.primary.opacity(0.14)
          : isDropTargeted
            ? Color.primary.opacity(0.08)
            : (showsHoverBackground && isHovered ? Color.primary.opacity(0.07) : .clear)
    )
    .cornerRadius(99)
    .contentShape(.capsule)
    .opacity(isReorderPreview ? 0.95 : 1)
    .overlay(
      Group {
        if editingSpaceId == space.id {
          RoundedRectangle(cornerRadius: 99)
            .stroke(Color.accentColor, lineWidth: 2)
        }
      }
    )
    .onHover { hovering in
      guard showsHoverBackground else {
        isHovered = false
        return
      }
      isHovered = hovering
    }
    .onChange(of: showsHoverBackground) { _, newValue in
      if !newValue {
        isHovered = false
      }
    }
    .background {
      SpaceTabContextMenuMonitor(
        isEnabled: !isReorderPreview,
        makeMenu: {
          SpaceTabItemContextMenuBuilder.makeMenu(
            space: space,
            appState: appState,
            onRename: onRename,
            onChooseEmoji: {
              isShowEmojiPicker = true
            }
          )
        }
      )
    }
    .onDrop(
      of: SpaceTabBarMetrics.clipRecordDropTypes,
      isTargeted: dropTargetBinding,
      perform: handleClipRecordDrop(providers:)
    )
    .gesture(
      DragGesture(minimumDistance: 0, coordinateSpace: .local)
        .onEnded { value in
          if suppressTapAfterDrag { return }
          // 当前点击时间
          let now = Date()
          // 当前点击位置
          let location = value.location
          // 图标区域的命中宽度
          let iconHitWidth: CGFloat = 28
          // 当前点击是否落在图标区域
          let isClickOnEmoji = location.x <= iconHitWidth

          // 当前 tab 是否处于编辑态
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
          // 当前这次点击是否满足双击条件
          var isDoubleClick = false
          if let lastAt = lastClickAt, let lastLoc = lastClickLocation {
            if now.timeIntervalSince(lastAt) <= 0.3 {
              // 当前点击与上次点击的横向距离
              let dx = location.x - lastLoc.x
              // 当前点击与上次点击的纵向距离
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

  private var dropTargetBinding: Binding<Bool>? {
    guard !isReorderPreview else { return nil }
    return $isDropTargeted
  }

  private func handleClipRecordDrop(providers: [NSItemProvider]) -> Bool {
    let draggingClipRecordID = appState.currentDraggingClipRecordID(
      maxAge: SpaceTabBarMetrics.clipRecordDragFallbackMaxAge
    )
    let providerSummaries = providers.map { provider in
      let identifiers = provider.registeredTypeIdentifiers.joined(separator: ",")
      let suggestedName = provider.suggestedName ?? "nil"
      return "types=[\(identifiers)] suggestedName=\(suggestedName)"
    }
    let providerSummaryText =
      providerSummaries.isEmpty ? "none" : providerSummaries.joined(separator: " | ")
    logger.info(
      """
      📥 收到卡片 drop: space=\(space.name), spaceID=\(space.id.uuidString), providers=\(providers.count), draggingClipRecordID=\(draggingClipRecordID?.uuidString ?? "nil"), providerDetails=\(providerSummaryText)
      """
    )

    let canLoadRecordIDFromProvider = ClipRecordInternalDrag.canLoadRecordID(from: providers)
    guard draggingClipRecordID != nil || canLoadRecordIDFromProvider else {
      logger.error("❌ drop 无法解析卡片 ID，provider 与应用内兜底都为空")
      return false
    }

    Task {
      let recordIDFromProvider =
        draggingClipRecordID == nil && canLoadRecordIDFromProvider
        ? await ClipRecordInternalDrag.loadRecordID(from: providers) : nil
      let recordID = recordIDFromProvider ?? draggingClipRecordID

      guard let recordID else {
        logger.error("❌ drop 无法解析卡片 ID，provider 与应用内兜底都为空")
        return
      }

      if recordIDFromProvider == nil {
        logger.info("🧭 使用应用内拖拽兜底卡片 ID: \(recordID.uuidString)")
      }

      if space.id == historyClipSpace.id {
        logger.info("📤 将卡片移出 Space: recordID=\(recordID.uuidString)")
        await Services.shared.clipSpaceStorageService.removeRecordFromSpace(recordID: recordID)
        await MainActor.run {
          appState.clearDraggingClipRecord()
        }
      } else {
        logger.info(
          "📦 准备移动卡片到 Space: recordID=\(recordID.uuidString), targetSpaceID=\(space.id.uuidString)"
        )
        await Services.shared.clipSpaceStorageService.moveRecordToSpace(
          recordID: recordID,
          spaceID: space.id
        )
        await MainActor.run {
          appState.clearDraggingClipRecord()
        }
      }
    }

    return true
  }
}

private struct SpaceNameView: View {
  @ObservedObject private var l10n = L10n.shared
  // 当前显示或编辑的 Space
  let space: ClipSpace
  // 当前 Space 是否处于选中态
  let isSelected: Bool
  // 当前 Space 是否处于悬停态
  let isHovered: Bool
  // 当前名称输入框是否处于编辑态
  let isEditing: Bool
  // 当前 Space 图标的表情选择器是否已打开
  let isEmojiPickerPresented: Bool
  // 通知父视图切换编辑态
  let onEditingIdChanged: (UUID?) -> Void
  // 正在编辑中的名称草稿
  @State private var newName: String = ""
  // 当前编辑流程是否已经提交或取消，避免失焦、按钮和快捷键重复触发保存
  @State private var didFinishEditing = false
  // IME 组合词阶段的 Return 可能随后触发 onSubmit，需要跳过那一次提交回调
  @State private var shouldSkipNextSubmitAfterMarkedTextReturn = false
  // 名称输入框的焦点控制
  @FocusState private var isTextFieldFocused: Bool

  var body: some View {
    HStack(spacing: 2) {
      Group {
        if isEditing {
          TextField(L10n.shared["general.name"], text: $newName)
            .textFieldStyle(.plain)
            .focused($isTextFieldFocused)
            .font(.system(size: 12, weight: .medium))
            .spaceTabAdaptivePrimaryForeground(isSelected: true, isHovered: false)
            .frame(maxWidth: 192)
            .fixedSize(horizontal: true, vertical: false)
            .onSubmit {
              saveNameAfterReturnKey()
            }
            .onKeyPress(.return) {
              guard shouldSaveNameAfterReturnKey() else {
                shouldSkipNextSubmitAfterMarkedTextReturn = true
                Task { @MainActor in
                  await Task.yield()
                  shouldSkipNextSubmitAfterMarkedTextReturn = false
                }
                return .ignored
              }

              shouldSkipNextSubmitAfterMarkedTextReturn = false
              saveName()
              return .handled
            }
            .onKeyPress(.escape) {
              cancelEditing()
              return .handled
            }
            .background {
              SpaceNameOutsideClickMonitor(
                isEnabled: isEditing,
                isEmojiPickerPresented: isEmojiPickerPresented
              ) {
                saveName()
              }
            }
        } else {
          Text(space.name)
            .spaceTabAdaptivePrimaryForeground(isSelected: isSelected, isHovered: isHovered)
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
    .onChange(of: isTextFieldFocused) { _, isFocused in
      guard isEditing, !isFocused else { return }
      Task { @MainActor in
        await Task.yield()
        guard
          SpaceNameEditingPolicy.shouldSaveAfterFocusChange(
            isEditing: isEditing,
            isFocused: isTextFieldFocused,
            isEmojiPickerPresented: isEmojiPickerPresented
          )
        else { return }
        saveName()
      }
    }
    .onChange(of: isEmojiPickerPresented) { _, isPresented in
      guard isEditing, !didFinishEditing, !isPresented else { return }
      isTextFieldFocused = true
    }
    .onAppear {
      // 如果初始化时就已经是编辑状态，需要立即开始编辑
      if isEditing {
        startEditing()
      }
    }
  }

  private func startEditing() {
    didFinishEditing = false
    shouldSkipNextSubmitAfterMarkedTextReturn = false
    // 将输入框初始化为当前名称
    newName = space.name
    // 使用 Task 确保在下一个 runloop 中设置聚焦，避免与动画冲突
    Task { @MainActor in
      guard isEditing, !didFinishEditing else { return }
      isTextFieldFocused = true
    }
  }

  private func saveNameAfterReturnKey() {
    if shouldSkipNextSubmitAfterMarkedTextReturn {
      shouldSkipNextSubmitAfterMarkedTextReturn = false
      return
    }

    guard shouldSaveNameAfterReturnKey() else { return }
    saveName()
  }

  private func shouldSaveNameAfterReturnKey() -> Bool {
    SpaceNameEditingPolicy.shouldSaveAfterReturnKey(
      hasMarkedText: SpaceNameMarkedTextReader.hasMarkedTextInKeyWindow()
    )
  }

  private func saveName() {
    guard !didFinishEditing else { return }
    didFinishEditing = true

    // 被更新的 Space ID
    let spaceID = space.id
    // 提交给存储层的新名称
    let updatedName = newName

    isTextFieldFocused = false
    withAnimation(.easeInOut(duration: 0.2)) {
      onEditingIdChanged(nil)
    }

    guard !updatedName.isEmpty, updatedName != space.name else {
      return
    }

    Task {
      await Services.shared.clipSpaceStorageService.updateSpace(id: spaceID, name: updatedName)
    }
  }

  private func cancelEditing() {
    guard !didFinishEditing else { return }
    didFinishEditing = true
    isTextFieldFocused = false
    newName = space.name
    withAnimation(.easeInOut(duration: 0.2)) {
      onEditingIdChanged(nil)
    }
  }
}

private enum SpaceNameMarkedTextReader {
  static func hasMarkedTextInKeyWindow() -> Bool {
    // SwiftUI TextField 的 IME 组合状态挂在 AppKit field editor 上。
    guard let textInputClient = NSApp.keyWindow?.firstResponder as? NSTextInputClient else {
      return false
    }

    return textInputClient.hasMarkedText()
  }
}

private struct SpaceNameOutsideClickMonitor: NSViewRepresentable {
  // 当前是否需要监听输入框外部点击
  let isEnabled: Bool
  // 当前 Space 图标的表情选择器是否已打开
  let isEmojiPickerPresented: Bool
  // 点击输入框外部时提交编辑
  let onClickOutside: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(
      isEmojiPickerPresented: isEmojiPickerPresented,
      onClickOutside: onClickOutside
    )
  }

  func makeNSView(context: Context) -> PassthroughView {
    let view = PassthroughView()
    context.coordinator.view = view
    context.coordinator.isEnabled = isEnabled
    context.coordinator.isEmojiPickerPresented = isEmojiPickerPresented
    context.coordinator.installMonitorIfNeeded()
    return view
  }

  func updateNSView(_ nsView: PassthroughView, context: Context) {
    context.coordinator.view = nsView
    context.coordinator.isEnabled = isEnabled
    context.coordinator.isEmojiPickerPresented = isEmojiPickerPresented
    context.coordinator.onClickOutside = onClickOutside
    context.coordinator.installMonitorIfNeeded()
  }

  static func dismantleNSView(_ nsView: PassthroughView, coordinator: Coordinator) {
    coordinator.removeMonitor()
    coordinator.view = nil
  }
}

extension SpaceNameOutsideClickMonitor {
  final class Coordinator {
    private static let leadingEmojiHitRegionWidth: CGFloat = 32
    private static let verticalEmojiHitRegionOutset: CGFloat = 10

    weak var view: PassthroughView?
    var isEnabled = false
    var isEmojiPickerPresented: Bool
    var onClickOutside: () -> Void
    private var monitor: Any?

    init(isEmojiPickerPresented: Bool, onClickOutside: @escaping () -> Void) {
      self.isEmojiPickerPresented = isEmojiPickerPresented
      self.onClickOutside = onClickOutside
    }

    func installMonitorIfNeeded() {
      guard monitor == nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(
        matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
      ) { [weak self] event in
        self?.handle(event)
        return event
      }
    }

    func removeMonitor() {
      guard let monitor else { return }
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }

    private func handle(_ event: NSEvent) {
      guard isEnabled, isEventOutsideView(event) else { return }
      let isInsideEmojiHitRegion = isEventInsideLeadingEmojiHitRegion(event)
      Task { @MainActor [weak self, isInsideEmojiHitRegion] in
        await Task.yield()
        guard
          let self,
          self.isEnabled,
          SpaceNameEditingPolicy.shouldSaveAfterDeferredOutsideClick(
            isEmojiPickerPresented: self.isEmojiPickerPresented,
            isInsideEmojiHitRegion: isInsideEmojiHitRegion
          )
        else { return }
        self.onClickOutside()
      }
    }

    private func isEventOutsideView(_ event: NSEvent) -> Bool {
      guard let (view, location) = viewLocation(for: event) else {
        return false
      }

      return !view.bounds.contains(location)
    }

    private func isEventInsideLeadingEmojiHitRegion(_ event: NSEvent) -> Bool {
      guard let (view, location) = viewLocation(for: event) else {
        return false
      }

      let bounds = view.bounds
      let emojiHitRegion = CGRect(
        x: bounds.minX - Self.leadingEmojiHitRegionWidth,
        y: bounds.minY - Self.verticalEmojiHitRegionOutset,
        width: Self.leadingEmojiHitRegionWidth,
        height: bounds.height + Self.verticalEmojiHitRegionOutset * 2
      )
      return emojiHitRegion.contains(location)
    }

    private func viewLocation(for event: NSEvent) -> (PassthroughView, CGPoint)? {
      guard
        let view,
        let window = view.window,
        event.window === window,
        !view.isHidden,
        view.superview != nil
      else {
        return nil
      }

      let location = view.convert(event.locationInWindow, from: nil)
      return (view, location)
    }
  }

  final class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
      nil
    }
  }
}

private struct SpaceIconView: View {
  // 当前 Space，用于读取和更新图标
  let space: ClipSpace
  // 当前 Space 是否处于选中态
  let isSelected: Bool
  // 当前 Space 是否处于悬停态
  let isHovered: Bool
  // 控制表情选择器显示状态
  @Binding var isShowEmojiPicker: Bool

  var body: some View {
    Group {
      if space.iconType == .symbol {
        Image(systemName: space.icon)
          .spaceTabAdaptivePrimaryForeground(isSelected: isSelected, isHovered: isHovered)
          .font(.system(size: 12, weight: .medium))
      } else {
        Text(space.icon.isEmpty ? "🔵" : space.icon)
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
    // 被更新图标的 Space ID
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

private struct SpaceTabAdaptivePrimaryForeground: ViewModifier {
  let isSelected: Bool
  let isHovered: Bool

  private var foregroundOpacity: Double {
    if isSelected {
      return 1.0
    }
    return isHovered ? 0.94 : 0.84
  }

  func body(content: Content) -> some View {
    content
      .foregroundStyle(.primary.opacity(foregroundOpacity))
  }
}

private extension View {
  func spaceTabAdaptivePrimaryForeground(
    isSelected: Bool = true,
    isHovered: Bool = false
  ) -> some View {
    modifier(
      SpaceTabAdaptivePrimaryForeground(
        isSelected: isSelected,
        isHovered: isHovered
      )
    )
  }
}

enum SpaceTabItemContextMenuBuilder {
  @MainActor
  static func makeMenu(
    space: ClipSpace,
    appState: AppState,
    onRename: @escaping () -> Void,
    onChooseEmoji: @escaping () -> Void
  ) -> NSMenu {
    let menu = NSMenu()
    menu.autoenablesItems = false

    if space.id == historyClipSpace.id {
      menu.addItem(
        makeMenuItem(title: L10n.shared["menu.erase_history"]) {
          Task {
            await Services.shared.clipRecordStorageService.eraseHistory()
          }
        }
      )
    } else {
      menu.addItem(
        makeMenuItem(title: L10n.shared["menu.rename"]) {
          onRename()
        }
      )
      menu.addItem(
        makeMenuItem(title: L10n.shared["menu.change_emoji"]) {
          onChooseEmoji()
        }
      )
      menu.addItem(.separator())
      menu.addItem(
        makeMenuItem(title: L10n.shared["menu.delete"]) {
          let spaceID = space.id
          Task {
            await Services.shared.clipSpaceStorageService.deleteSpace(id: spaceID)
          }
          if space.id == appState.selectedClipSpace.id {
            appState.selectClipSpace(historyClipSpace)
          }
        }
      )
    }

    return menu
  }

  private static func makeMenuItem(title: String, action: @escaping () -> Void) -> NSMenuItem {
    let target = ClosureMenuTarget(action: action)
    let item = NSMenuItem(title: title, action: #selector(ClosureMenuTarget.invoke), keyEquivalent: "")
    item.target = target
    item.representedObject = target
    return item
  }

  private final class ClosureMenuTarget: NSObject {
    private let action: () -> Void

    init(action: @escaping () -> Void) {
      self.action = action
    }

    @objc func invoke() {
      action()
    }
  }
}

private struct SpaceTabContextMenuMonitor: NSViewRepresentable {
  let isEnabled: Bool
  let makeMenu: @MainActor () -> NSMenu

  func makeCoordinator() -> Coordinator {
    Coordinator(isEnabled: isEnabled, makeMenu: makeMenu)
  }

  func makeNSView(context: Context) -> PassthroughView {
    let view = PassthroughView()
    context.coordinator.view = view
    context.coordinator.isEnabled = isEnabled
    context.coordinator.makeMenu = makeMenu
    context.coordinator.syncMonitor()
    return view
  }

  func updateNSView(_ nsView: PassthroughView, context: Context) {
    context.coordinator.view = nsView
    context.coordinator.isEnabled = isEnabled
    context.coordinator.makeMenu = makeMenu
    context.coordinator.syncMonitor()
  }

  static func dismantleNSView(_ nsView: PassthroughView, coordinator: Coordinator) {
    coordinator.removeMonitor()
    coordinator.view = nil
  }

  final class Coordinator {
    weak var view: PassthroughView?
    var isEnabled: Bool
    var makeMenu: @MainActor () -> NSMenu
    private var monitor: Any?

    init(isEnabled: Bool, makeMenu: @escaping @MainActor () -> NSMenu) {
      self.isEnabled = isEnabled
      self.makeMenu = makeMenu
    }

    deinit {
      removeMonitor()
    }

    func syncMonitor() {
      if isEnabled {
        installMonitorIfNeeded()
      } else {
        removeMonitor()
      }
    }

    private func installMonitorIfNeeded() {
      guard monitor == nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) {
        [weak self] event in
        guard let self else { return event }
        return self.handle(event)
      }
    }

    func removeMonitor() {
      guard let monitor else { return }
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
      let isContextClick =
        event.type == .rightMouseDown
        || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
      guard isContextClick else {
        return event
      }

      guard
        let view,
        let window = view.window,
        event.window === window,
        !view.isHidden,
        view.superview != nil
      else {
        return event
      }

      let location = view.convert(event.locationInWindow, from: nil)
      guard view.bounds.contains(location) else {
        return event
      }

      MainActor.assumeIsolated {
        let menu = makeMenu()
        NSMenu.popUpContextMenu(menu, with: event, for: view)
      }
      return nil
    }
  }

  final class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
      nil
    }
  }
}

private struct NewSpaceButton: View {
  // 创建成功后回传新 Space ID
  let onSpaceCreated: (UUID) -> Void

  public var body: some View {
    Button(
      action: {
        Task {
          // 刚创建出来的新 Space ID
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
