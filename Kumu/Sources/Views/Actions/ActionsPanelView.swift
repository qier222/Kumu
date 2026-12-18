import AppKit
import SwiftUI
import SwiftUIIntrospect

struct ActionsPanelView: View {
  private static let actionListPadding: CGFloat = 8
  private static let actionRowHeight: CGFloat = 36
  private static let actionRowSpacing: CGFloat = 2
  private static let actionScrollStep: CGFloat = actionRowHeight + actionRowSpacing

  let clipRecord: ClipRecord
  let onClose: () -> Void
  let onPaste: (ClipRecordAction) -> Void
  let onSaveAndPaste: (ClipRecordAction) -> Void

  @FocusState private var isSearchFocused: Bool
  @State private var query = ""
  @State private var selectedIndex = 0
  @State private var actionScrollView: NSScrollView?
  @State private var hasSubmittedAction = false
  @Environment(AppState.self) private var appState
  @ObservedObject private var l10n = L10n.shared

  private var actions: [ClipRecordAction] {
    ClipRecordActionResolver.filteredActions(for: clipRecord, query: query)
  }

  private var selectedAction: ClipRecordAction? {
    guard actions.indices.contains(selectedIndex) else {
      return actions.first
    }

    return actions[selectedIndex]
  }

  private var canSubmitSelectedAction: Bool {
    selectedAction?.isOutputValid == true
  }

  var body: some View {
    VStack(spacing: 0) {
      searchBar

      Divider()

      HStack(spacing: 0) {
        actionList
          .frame(width: 214)

        Divider()

        ActionPreviewPane(action: selectedAction)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }

      Divider()

      footer
    }
    .frame(width: 520, height: 430)
    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .stroke(.white.opacity(0.14), lineWidth: 1)
    )
    .overlay(
      ActionsPanelKeyMonitor(
        isEnabled: appState.actionsPopoverClipRecordID == clipRecord.id,
        onMove: moveSelection,
        onSubmit: pasteSelectedAction,
        onSaveAndSubmit: saveAndPasteSelectedAction,
        onCancel: onClose
      )
    )
    .onAppear {
      focusSearchField()
    }
    .onTapGesture {
      focusSearchField()
    }
    .onChange(of: isSearchFocused) { _, isFocused in
      guard !isFocused else {
        return
      }

      focusSearchField()
    }
    .onChange(of: query) { _, _ in
      selectedIndex = 0
      Task { @MainActor in
        await Task.yield()
        scrollActionListToTop()
      }
    }
  }

  private var searchBar: some View {
    HStack(spacing: 12) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 16, weight: .medium))
        .foregroundStyle(.primary.opacity(0.72))
        .frame(width: 20, height: 20)

      TextField(l10n["actions.search_placeholder"], text: $query)
        .textFieldStyle(.plain)
        .font(.system(size: 19, weight: .medium))
        .foregroundStyle(.primary)
        .focused($isSearchFocused)
    }
    .padding(.horizontal, 16)
    .frame(height: 48)
  }

  private var actionList: some View {
    ScrollView(.vertical) {
      LazyVStack(spacing: Self.actionRowSpacing) {
        ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
          ActionResultRow(action: action, isSelected: index == selectedIndex)
            .onTapGesture {
              selectedIndex = index
            }
        }
      }
      .padding(Self.actionListPadding)
    }
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
      actionScrollView = scrollView
    }
    .frame(maxHeight: .infinity)
    .overlay {
      if actions.isEmpty {
        Text(l10n["actions.no_results"])
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(.primary.opacity(0.78))
      }
    }
    .onChange(of: selectedIndex) { _, _ in
      scrollSelectedActionIntoVisibleRangeIfNeeded()
    }
  }

  private var footer: some View {
    HStack(spacing: 12) {
      Spacer(minLength: 0)

      ActionFooterButton(
        title: l10n["actions.footer.save_and_paste"],
        keys: ["⌘", "↵"],
        isEnabled: canSubmitSelectedAction,
        action: saveAndPasteSelectedAction
      )

      Divider()
        .frame(height: 18)

      ActionFooterButton(
        title: l10n["actions.footer.paste"],
        keys: ["↵"],
        isEnabled: canSubmitSelectedAction,
        action: pasteSelectedAction
      )
    }
    .padding(.horizontal, 12)
    .frame(height: 44)
  }

  private func moveSelection(_ delta: Int) {
    guard !actions.isEmpty else {
      selectedIndex = 0
      return
    }

    selectedIndex = min(max(selectedIndex + delta, 0), actions.count - 1)
  }

  private func scrollSelectedActionIntoVisibleRangeIfNeeded() {
    guard
      actions.indices.contains(selectedIndex),
      let actionScrollView,
      let documentView = actionScrollView.documentView
    else {
      return
    }

    let visibleBounds = actionScrollView.contentView.bounds
    let rowTop =
      Self.actionListPadding
      + CGFloat(selectedIndex) * (Self.actionRowHeight + Self.actionRowSpacing)
    let rowBottom = rowTop + Self.actionRowHeight

    let currentY = visibleBounds.origin.y
    let maxY = max(documentView.bounds.height - visibleBounds.height, 0)
    let targetY: CGFloat?

    if rowTop < visibleBounds.minY {
      targetY = max(currentY - Self.actionScrollStep, 0)
    } else if rowBottom > visibleBounds.maxY {
      targetY = min(currentY + Self.actionScrollStep, maxY)
    } else {
      targetY = nil
    }

    guard let targetY else {
      return
    }

    actionScrollView.contentView.scroll(to: NSPoint(x: visibleBounds.origin.x, y: targetY))
    actionScrollView.reflectScrolledClipView(actionScrollView.contentView)
  }

  private func scrollActionListToTop() {
    guard let actionScrollView else {
      return
    }

    actionScrollView.contentView.scroll(to: NSPoint(x: 0, y: 0))
    actionScrollView.reflectScrolledClipView(actionScrollView.contentView)
  }

  private func pasteSelectedAction() {
    submitSelectedAction(saveAndPaste: false)
  }

  private func saveAndPasteSelectedAction() {
    submitSelectedAction(saveAndPaste: true)
  }

  private func submitSelectedAction(saveAndPaste: Bool) {
    guard !hasSubmittedAction, let selectedAction, selectedAction.isOutputValid else {
      return
    }

    hasSubmittedAction = true

    Task { @MainActor in
      await Task.yield()
      if saveAndPaste {
        onSaveAndPaste(selectedAction)
      } else {
        onPaste(selectedAction)
      }
    }
  }

  private func focusSearchField() {
    Task { @MainActor in
      await Task.yield()
      isSearchFocused = true
    }
  }
}

private struct ActionResultRow: View {
  let action: ClipRecordAction
  let isSelected: Bool

  var body: some View {
    HStack(spacing: 8) {
      Text(action.title)
        .font(.system(size: 13, weight: .semibold))
        .lineLimit(1)

      Spacer(minLength: 0)
    }
    .foregroundStyle(.primary)
    .padding(.horizontal, 10)
    .frame(height: 36)
    .background(isSelected ? Color.primary.opacity(0.16) : Color.clear)
    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
  }
}

private struct ActionPreviewPane: View {
  let action: ClipRecordAction?
  @ObservedObject private var l10n = L10n.shared

  var body: some View {
    TextPreviewCard(
      title: l10n["actions.result"],
      text: action?.output ?? "",
      errorText: action?.outputError
    )
    .padding(16)
  }
}

private struct TextPreviewCard: View {
  let title: String
  let text: String
  let errorText: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(title)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(.primary.opacity(0.78))
        .textCase(.uppercase)

      ScrollView(.vertical) {
        Text(errorText ?? text)
          .font(.system(size: 13, weight: .medium, design: .monospaced))
          .foregroundStyle(errorText == nil ? Color.primary.opacity(0.92) : Color.red.opacity(0.86))
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .topLeading)
          .padding(12)
      }
      .background(Color.secondary.opacity(0.12))
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .stroke(.white.opacity(0.12), lineWidth: 1)
      )

      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

private struct ActionFooterButton: View {
  let title: String
  let keys: [String]
  let isEnabled: Bool
  let action: () -> Void
  @State private var isHovered = false

  var body: some View {
    Button(action: action) {
      HStack(spacing: 5) {
        Text(title)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(isEnabled ? Color.primary.opacity(0.92) : Color.primary.opacity(0.5))
          .lineLimit(1)

        HStack(spacing: 3) {
          ForEach(keys, id: \.self) { key in
            Text(key)
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(.primary.opacity(0.96))
              .frame(minWidth: 18, minHeight: 18)
              .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                  .fill(Color.primary.opacity(0.08))
              )
              .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                  .stroke(Color.primary.opacity(0.1), lineWidth: 1)
              )
          }
        }
      }
      .padding(.horizontal, 6)
      .frame(height: 28)
      .background(isEnabled && isHovered ? Color.primary.opacity(0.08) : Color.clear)
      .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
    .buttonStyle(.plain)
    .disabled(!isEnabled)
    .onHover { isHovered in
      self.isHovered = isHovered
    }
  }
}

private struct ActionsPanelKeyMonitor: NSViewRepresentable {
  let isEnabled: Bool
  let onMove: (Int) -> Void
  let onSubmit: () -> Void
  let onSaveAndSubmit: () -> Void
  let onCancel: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(
      isEnabled: isEnabled,
      onMove: onMove,
      onSubmit: onSubmit,
      onSaveAndSubmit: onSaveAndSubmit,
      onCancel: onCancel
    )
  }

  func makeNSView(context: Context) -> KeyMonitorView {
    let view = KeyMonitorView()
    context.coordinator.view = view
    context.coordinator.installMonitorIfNeeded()
    return view
  }

  func updateNSView(_ nsView: KeyMonitorView, context: Context) {
    context.coordinator.view = nsView
    context.coordinator.isEnabled = isEnabled
    context.coordinator.onMove = onMove
    context.coordinator.onSubmit = onSubmit
    context.coordinator.onSaveAndSubmit = onSaveAndSubmit
    context.coordinator.onCancel = onCancel
    context.coordinator.installMonitorIfNeeded()
  }

  static func dismantleNSView(_ nsView: KeyMonitorView, coordinator: Coordinator) {
    coordinator.removeMonitor()
    coordinator.view = nil
  }
}

extension ActionsPanelKeyMonitor {
  final class Coordinator {
    weak var view: KeyMonitorView?
    var isEnabled: Bool
    var onMove: (Int) -> Void
    var onSubmit: () -> Void
    var onSaveAndSubmit: () -> Void
    var onCancel: () -> Void
    private var monitor: Any?

    init(
      isEnabled: Bool,
      onMove: @escaping (Int) -> Void,
      onSubmit: @escaping () -> Void,
      onSaveAndSubmit: @escaping () -> Void,
      onCancel: @escaping () -> Void
    ) {
      self.isEnabled = isEnabled
      self.onMove = onMove
      self.onSubmit = onSubmit
      self.onSaveAndSubmit = onSaveAndSubmit
      self.onCancel = onCancel
    }

    func installMonitorIfNeeded() {
      guard monitor == nil else {
        return
      }

      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
        self?.handle(event) ?? event
      }
    }

    func removeMonitor() {
      guard let monitor else {
        return
      }

      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
      guard isEnabled, let view, view.window != nil else {
        return event
      }

      if event.specialKey == .upArrow {
        onMove(-1)
        return nil
      }
      if event.specialKey == .downArrow {
        onMove(1)
        return nil
      }
      if isEscape(event) {
        onCancel()
        return nil
      }
      if isCommandReturn(event) {
        onSaveAndSubmit()
        return nil
      }
      if event.specialKey == .enter || isReturn(event) {
        onSubmit()
        return nil
      }

      return event
    }

    private func isReturn(_ event: NSEvent) -> Bool {
      guard let scalar = event.charactersIgnoringModifiers?.unicodeScalars.first else {
        return false
      }

      return scalar.value == 0x0D || scalar.value == 0x0A
    }

    private func isCommandReturn(_ event: NSEvent) -> Bool {
      let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
      return modifiers.contains(.command) && (event.specialKey == .enter || isReturn(event))
    }

    private func isEscape(_ event: NSEvent) -> Bool {
      guard let scalar = event.charactersIgnoringModifiers?.unicodeScalars.first else {
        return false
      }

      return scalar.value == 0x1B
    }
  }

  final class KeyMonitorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
      nil
    }
  }
}
