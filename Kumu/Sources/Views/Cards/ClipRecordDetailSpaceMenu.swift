import AppKit
import SwiftData
import SwiftUI

struct ClipRecordDetailSpaceMenu: View {
  @Query(
    sort: [
      SortDescriptor(\ClipSpace.sortOrder, order: .forward),
      SortDescriptor(\ClipSpace.createdAt, order: .forward),
    ]
  ) private var spaces: [ClipSpace]

  let clipRecord: ClipRecord
  @State private var menuAnchorView: NSView?
  @State private var isHovered = false

  var body: some View {
    Button(action: showMenu) {
      HStack(spacing: 6) {
        ClipRecordDetailSpaceIcon(space: currentSpace)

        Text(currentSpaceTitle)
          .font(.system(size: 12, weight: .semibold))
          .lineLimit(1)
          .truncationMode(.tail)
          .layoutPriority(1)

        Image(systemName: "chevron.down")
          .font(.system(size: 9, weight: .bold))
          .foregroundStyle(.tertiary)
      }
      .foregroundStyle(.primary)
      .padding(.horizontal, 8)
      .padding(.vertical, 4)
      .background {
        Capsule()
          .fill(isHovered ? Color.secondary.opacity(0.12) : Color.clear)
      }
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .background {
      ClipRecordDetailSpaceMenuAnchorView { view in
        menuAnchorView = view
      }
    }
  }

  private var currentSpace: ClipSpace {
    clipRecord.space ?? historyClipSpace
  }

  private var currentSpaceTitle: String {
    let name = currentSpace.name.trimmingCharacters(in: .whitespacesAndNewlines)
    return name.isEmpty ? L10n.shared["general.untitled"] : name
  }

  private func menuTitle(for space: ClipSpace, isSelected: Bool) -> String {
    let prefix = isSelected ? "✓ " : ""
    if space.iconType == .emoji, !space.icon.isEmpty {
      return "\(prefix)\(space.icon) \(space.name)"
    }

    return "\(prefix)\(space.name)"
  }

  private func showMenu() {
    let menu = NSMenu()
    menu.autoenablesItems = false

    addSpaceMenuItem(
      to: menu,
      title: menuTitle(for: historyClipSpace, isSelected: clipRecord.space == nil),
      action: moveToHistory
    )

    if !spaces.isEmpty {
      menu.addItem(.separator())
    }

    for space in spaces {
      addSpaceMenuItem(
        to: menu,
        title: menuTitle(for: space, isSelected: clipRecord.space?.id == space.id),
        action: { move(to: space) }
      )
    }

    menu.addItem(.separator())

    let newSpaceItem = NSMenuItem(
      title: L10n.shared["menu.new_space"],
      action: #selector(MenuActionHandler.handleAction(_:)),
      keyEquivalent: ""
    )
    newSpaceItem.image = NSImage(systemSymbolName: "plus", accessibilityDescription: nil)
    newSpaceItem.representedObject = createSpaceAndMove
    newSpaceItem.target = MenuActionHandler.shared
    menu.addItem(newSpaceItem)

    popUp(menu)
  }

  private func addSpaceMenuItem(to menu: NSMenu, title: String, action: @escaping () -> Void) {
    let item = NSMenuItem(
      title: title,
      action: #selector(MenuActionHandler.handleAction(_:)),
      keyEquivalent: ""
    )
    item.representedObject = action
    item.target = MenuActionHandler.shared
    menu.addItem(item)
  }

  private func popUp(_ menu: NSMenu) {
    guard let anchorView = menuAnchorView,
      let window = anchorView.window,
      let contentView = window.contentView
    else {
      return
    }

    let anchorRect = anchorView.convert(anchorView.bounds, to: contentView)
    let horizontalMargin: CGFloat = 8
    let verticalGap: CGFloat = 3
    let menuX = min(
      max(anchorRect.maxX - menu.size.width, contentView.bounds.minX + horizontalMargin),
      contentView.bounds.maxX - menu.size.width - horizontalMargin
    )
    let menuY = contentView.isFlipped
      ? anchorRect.maxY + verticalGap
      : anchorRect.minY - verticalGap
    let menuPoint = NSPoint(
      x: menuX,
      y: menuY
    )

    menu.popUp(positioning: nil, at: menuPoint, in: contentView)
  }

  private func move(to space: ClipSpace) {
    let recordID = clipRecord.id
    let spaceID = space.id
    Task {
      await Services.shared.clipSpaceStorageService.moveRecordToSpace(
        recordID: recordID,
        spaceID: spaceID
      )
    }
  }

  private func moveToHistory() {
    let recordID = clipRecord.id
    Task {
      await Services.shared.clipSpaceStorageService.removeRecordFromSpace(recordID: recordID)
    }
  }

  private func createSpaceAndMove() {
    let recordID = clipRecord.id
    Task {
      guard let newSpaceID = await Services.shared.clipSpaceStorageService.createSpace() else {
        return
      }

      await Services.shared.clipSpaceStorageService.moveRecordToSpace(
        recordID: recordID,
        spaceID: newSpaceID
      )
    }
  }

  @objc private final class MenuActionHandler: NSObject {
    static let shared = MenuActionHandler()

    @objc func handleAction(_ sender: NSMenuItem) {
      guard let action = sender.representedObject as? () -> Void else { return }
      action()
    }
  }
}

private struct ClipRecordDetailSpaceMenuAnchorView: NSViewRepresentable {
  let onResolve: (NSView?) -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(onResolve: onResolve)
  }

  func makeNSView(context: Context) -> NSView {
    let view = NSView()
    context.coordinator.resolve(view)
    return view
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    context.coordinator.onResolve = onResolve
    context.coordinator.resolve(nsView)
  }

  static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
    coordinator.resolve(nil)
  }

  final class Coordinator {
    var onResolve: (NSView?) -> Void

    init(onResolve: @escaping (NSView?) -> Void) {
      self.onResolve = onResolve
    }

    func resolve(_ view: NSView?) {
      Task { @MainActor in
        self.onResolve(view)
      }
    }
  }
}

private struct ClipRecordDetailSpaceIcon: View {
  let space: ClipSpace

  var body: some View {
    Group {
      if space.iconType == .symbol {
        Image(systemName: space.icon.isEmpty ? "circle" : space.icon)
      } else {
        Text(space.icon.isEmpty ? "●" : space.icon)
      }
    }
    .font(.system(size: 12, weight: .semibold))
    .frame(width: 16, height: 16)
  }
}
