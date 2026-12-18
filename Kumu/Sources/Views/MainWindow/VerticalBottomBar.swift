import AppKit
import Logging
import SwiftData
import SwiftUI

public struct VerticalBottomBar: View {
  @Environment(AppState.self) private var appState
  @ObservedObject private var l10n = L10n.shared
  @Query(
    sort: [
      SortDescriptor(\ClipSpace.sortOrder, order: .forward),
      SortDescriptor(\ClipSpace.createdAt, order: .forward),
    ]
  ) private var availableSpaces: [ClipSpace]
  @State private var isPanelVisible = false
  @State private var isCreateSpacePanelVisible = false
  @State private var newSpaceName = ""
  @FocusState private var isTextFieldFocused: Bool
  private let logger = Logger(label: Constants.loggerLabel("vertical-bottom-bar"))

  public init() {}

  public var body: some View {
    // Main Controls
    HStack {
      // Space Switcher
      Button(action: {
        print("🔄 Space Switcher clicked")
        withAnimation(.easeInOut(duration: 0.2)) {
          isPanelVisible.toggle()
        }
      }) {
        HStack {
          Text(appState.selectedClipSpace.name)
            .foregroundColor(.primary)
            .font(.system(size: 13, weight: .semibold))
        }
        .frame(maxWidth: .infinity, maxHeight: 36, alignment: .leading)
      }
      .buttonStyle(.plain)
      .frame(maxWidth: .infinity, maxHeight: 36, alignment: .leading)
      .glassEffect(.regular.interactive(), in: .capsule)
      .background {
        ClipRecordDropTargetView(
          isEnabled: true,
          canAcceptPasteboard: { pasteboard in
            ClipRecordInternalDrag.canAcceptDrop(from: pasteboard, appState: appState)
          },
          onDropTargetedChanged: { targeted in
            guard targeted, !isPanelVisible else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
              isPanelVisible = true
            }
          },
          onPerformDrop: { pasteboard in
            handleClipRecordDrop(pasteboard: pasteboard, targetSpace: appState.selectedClipSpace)
          }
        )
      }

      // Plus Button
      Button(action: {
        print("➕ Create Space Button pressed")
        withAnimation(.easeInOut(duration: 0.2)) {
          isCreateSpacePanelVisible.toggle()
          if isCreateSpacePanelVisible {
            newSpaceName = ""
            isTextFieldFocused = true
          }
        }
      }) {
        Image(systemName: "plus")
          .foregroundColor(.primary)
          .font(.system(size: 13, weight: .semibold))
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
      }
      .buttonStyle(.glass)
      .frame(width: 36, height: 36, alignment: .center)
      .cornerRadius(99)
      .shadow(color: .black.opacity(0.1), radius: 8)
    }
    .padding(8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .overlay(
      // Space Switcher Panel
      Group {
        if isPanelVisible {
          SpaceSwitcherPanel(
            selectedSpace: appState.selectedClipSpace,
            availableSpaces: availableSpaces,
            appState: appState,
            onSpaceSelected: { space in
              withAnimation(.easeInOut(duration: 0.2)) {
                appState.selectClipSpace(space)
                isPanelVisible = false
              }
            },
            onClipRecordDropped: { pasteboard, space in
              let handled = handleClipRecordDrop(pasteboard: pasteboard, targetSpace: space)
              if handled {
                withAnimation(.easeInOut(duration: 0.2)) {
                  isPanelVisible = false
                }
              }
              return handled
            }
          )
          .transition(.opacity.combined(with: .move(edge: .top)))
        }
      }
      .padding(.leading, 8)
      .offset(y: 52),  // 将 Panel 向下偏移到顶部栏下方，避免被窗口上边缘裁剪
      alignment: .topLeading
    )
    .overlay(
      // Create Space Panel
      Group {
        if isCreateSpacePanelVisible {
          VStack(spacing: 8) {
            HStack {
              TextField(L10n.shared["general.space_name"], text: $newSpaceName)
                .textFieldStyle(.plain)
                .focused($isTextFieldFocused)
                .font(.system(size: 13, weight: .semibold))
                .onSubmit {
                  createNewSpace()
                }

              Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                  isCreateSpacePanelVisible = false
                }
              }) {
                Image(systemName: "xmark")
                  .foregroundColor(.secondary)
                  .font(.system(size: 11, weight: .semibold))
              }
              .buttonStyle(.plain)
            }

            HStack {
              Spacer()

              Button(L10n.shared["general.cancel"]) {
                withAnimation(.easeInOut(duration: 0.2)) {
                  isCreateSpacePanelVisible = false
                }
              }
              .buttonStyle(.plain)
              .foregroundColor(.secondary)
              .font(.system(size: 12, weight: .medium))

              Button(L10n.shared["general.create"]) {
                createNewSpace()
              }
              .buttonStyle(.borderedProminent)
              .controlSize(.small)
              .disabled(newSpaceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
          }
          .frame(width: 240, height: 80)
          .padding(12)
          .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
          .transition(.opacity.combined(with: .move(edge: .top)))
        }
      }
      .offset(y: -100),  // 将 Panel 向上偏移，不占用内部空间
      alignment: .topTrailing
    )
  }

  // MARK: - Private Methods

  private func handleClipRecordDrop(pasteboard: NSPasteboard, targetSpace: ClipSpace) -> Bool {
    guard let recordID = ClipRecordInternalDrag.resolveRecordID(from: pasteboard, appState: appState)
    else {
      logger.error("❌ 竖排合集 drop 无法解析卡片 ID")
      return false
    }

    let targetSpaceID = targetSpace.id
    Task {
      if targetSpaceID == historyClipSpace.id {
        logger.info("📤 竖排将卡片移出 Space: recordID=\(recordID.uuidString)")
        await Services.shared.clipSpaceStorageService.removeRecordFromSpace(recordID: recordID)
      } else {
        logger.info(
          "📦 竖排准备移动卡片到 Space: recordID=\(recordID.uuidString), targetSpaceID=\(targetSpaceID.uuidString)"
        )
        await Services.shared.clipSpaceStorageService.moveRecordToSpace(
          recordID: recordID,
          spaceID: targetSpaceID
        )
      }
      await MainActor.run {
        appState.clearDraggingClipRecord()
      }
    }

    return true
  }

  private func createNewSpace() {
    let trimmedName = newSpaceName.trimmingCharacters(in: .whitespacesAndNewlines)

    guard !trimmedName.isEmpty else {
      logger.warning("⚠️ Space 名称不能为空")
      return
    }

    logger.info("➕ 开始创建新的 Space: \(trimmedName)")

    Task {
      guard await Services.shared.clipSpaceStorageService.createSpace(name: trimmedName) != nil else {
        logger.error("❌ 创建 Space 失败")
        return
      }

      logger.info("✅ 成功创建新的 Space: \(trimmedName)")

      await MainActor.run {
        withAnimation(.easeInOut(duration: 0.2)) {
          isCreateSpacePanelVisible = false
          newSpaceName = ""
        }
      }
    }
  }
}

// MARK: - SpaceSwitcherPanel

private struct SpaceSwitcherPanel: View {
  let selectedSpace: ClipSpace
  let availableSpaces: [ClipSpace]
  let appState: AppState
  let onSpaceSelected: (ClipSpace) -> Void
  let onClipRecordDropped: (NSPasteboard, ClipSpace) -> Bool

  var body: some View {
    VStack(spacing: 4) {
      // 剪贴板（默认空间）
      SpaceItem(
        space: historyClipSpace,
        name: historyClipSpace.name,
        isSelected: selectedSpace.id == historyClipSpace.id,
        appState: appState,
        onTap: { onSpaceSelected(historyClipSpace) },
        onDropPasteboard: { pasteboard in
          onClipRecordDropped(pasteboard, historyClipSpace)
        }
      )

      // 分隔线（如果有自定义空间）
      if !availableSpaces.isEmpty {
        Divider()
          .frame(height: 1)
          .background(Color.secondary.opacity(0.3))
          .padding(.horizontal, 8)
      }

      // 自定义 ClipSpace 列表
      ForEach(availableSpaces, id: \.id) { space in
        SpaceItem(
          space: space,
          name: space.name,
          isSelected: selectedSpace.id == space.id,
          appState: appState,
          onTap: { onSpaceSelected(space) },
          onDropPasteboard: { pasteboard in
            onClipRecordDropped(pasteboard, space)
          }
        )
      }
    }
    .frame(width: 200)
    .padding(8)
    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
  }
}

// MARK: - SpaceItem

private struct SpaceItem: View {
  let space: ClipSpace
  let name: String
  let isSelected: Bool
  let appState: AppState
  let onTap: () -> Void
  let onDropPasteboard: (NSPasteboard) -> Bool
  @State private var isDropTargeted = false

  var body: some View {
    Button(action: onTap) {
      HStack {
        // 空间图标
        Image(systemName: isSelected ? "folder.fill" : "folder")
          .foregroundStyle(.primary.opacity(isSelected ? 1.0 : 0.84))
          .font(.system(size: 12, weight: .medium))
          .frame(width: 16, height: 16)

        // 空间名称
        Text(name)
          .foregroundStyle(.primary.opacity(isSelected ? 1.0 : 0.84))
          .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
          .lineLimit(1)
          .truncationMode(.tail)

        Spacer()

        // 选中指示器
        if isSelected {
          Image(systemName: "checkmark")
            .foregroundStyle(.primary)
            .font(.system(size: 11, weight: .semibold))
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .frame(height: 32)
      .padding(.horizontal, 8)
      .background(
        RoundedRectangle(cornerRadius: 8)
          .fill(
            isSelected
              ? Color.primary.opacity(0.14)
              : (isDropTargeted ? Color.primary.opacity(0.08) : Color.clear)
          )
      )
      .overlay(
        RoundedRectangle(cornerRadius: 8)
          .stroke(isDropTargeted ? Color.accentColor.opacity(0.85) : .clear, lineWidth: 1.5)
      )
    }
    .buttonStyle(.plain)
    .background {
      ClipRecordDropTargetView(
        isEnabled: true,
        canAcceptPasteboard: { pasteboard in
          ClipRecordInternalDrag.canAcceptDrop(from: pasteboard, appState: appState)
        },
        onDropTargetedChanged: { targeted in
          isDropTargeted = targeted
        },
        onPerformDrop: onDropPasteboard
      )
    }
  }
}
