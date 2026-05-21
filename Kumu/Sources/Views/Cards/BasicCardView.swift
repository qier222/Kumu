import SwiftUI
import Logging

struct BasicCardView<Content: View>: View {
  let clipRecord: ClipRecord
  let onDelete: (ClipRecord) -> Void
  let content: Content
  private let logger = Logger(label: Constants.loggerLabel("basic-card-view"))
  @Environment(\.colorScheme) private var colorScheme
  @Environment(AppState.self) private var appState

  init(
    clipRecord: ClipRecord,
    onDelete: @escaping (ClipRecord) -> Void,
    @ViewBuilder content: () -> Content
  ) {
    self.clipRecord = clipRecord
    self.onDelete = onDelete
    self.content = content()
  }

  var body: some View {
    let isSelected = clipRecord.id == appState.selectedClipRecord?.id
    let baseCard = cardBody(isSelected: isSelected)

    if ClipRecordDragItemProvider.canMake(for: clipRecord) {
      baseCard
        .onDrag {
          selectCard()
          logger.info("🫳 开始拖拽卡片: \(clipRecord.id.uuidString)")
          appState.beginDraggingClipRecord(id: clipRecord.id)
          Services.shared.mainWindowManager.beginClipRecordDragMonitoring()
          return ClipRecordDragItemProvider.make(for: clipRecord) ?? NSItemProvider()
        } preview: {
          cardBody(isSelected: false)
            .opacity(0.92)
            .shadow(color: .black.opacity(0.16), radius: 12, x: 0, y: 8)
        }
    } else {
      baseCard
    }
  }

  private func cardBody(isSelected: Bool) -> some View {
    ZStack(alignment: .topLeading) {
      content
    }
    .frame(width: UISizes.CardSize.width, height: UISizes.CardSize.height, alignment: .topLeading)
    .background(colorScheme == .light ? .white.opacity(0.75) : .black.opacity(0.3))
    .frame(alignment: .topLeading)
    .cornerRadius(20)
    .shadow(color: .black.opacity(cardShadowOpacity), radius: 10, x: 0, y: 5)
    .overlay(
      RoundedRectangle(cornerRadius: 20)
        .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 2)
    )
    .background(
      CardMouseDownMonitor(
        onLeftMouseDown: { clickCount in
          selectCard()
          if clickCount == 2 {
            paste(clipRecord)
          }
        },
        onRightMouseDown: {
          selectCard()
        }
      )
    )
    .contentShape(RoundedRectangle(cornerRadius: 20))
    .contextMenu {
      CardContextMenu(clipRecord: clipRecord) {
        onDelete(clipRecord)
      }
    }
    .popover(
      isPresented: actionsPopoverBinding,
      attachmentAnchor: .rect(.bounds),
      arrowEdge: .top
    ) {
      ActionsPanelView(
        clipRecord: clipRecord,
        onClose: {
          appState.hideActionsPopover()
        },
        onPaste: { action in
          guard action.isOutputValid else {
            return
          }

          appState.hideActionsPopover()
          Services.shared.pasteService.pasteText(action.output, from: clipRecord)
        },
        onSaveAndPaste: { action in
          guard action.isOutputValid else {
            return
          }

          appState.hideActionsPopover()
          Task { @MainActor in
            let source = ClipRecordSource(
              name: Constants.appName,
              bundleId: Constants.bundleIdentifier
            )
            switch action.outputType {
            case .color:
              _ = await Services.shared.clipRecordStorageService.addColor(
                source: source,
                text: action.output,
                color: action.output,
                colorFormat: action.colorFormat ?? .hex
              )
            case .text:
              _ = await Services.shared.clipRecordStorageService.addText(
                source: source,
                text: action.output
              )
            case .image, .files, .video, .richText, .link:
              break
            }
            Services.shared.pasteService.pasteText(action.output, from: clipRecord)
          }
        }
      )
      .environment(appState)
    }
    .popover(
      isPresented: detailPopoverBinding,
      attachmentAnchor: .rect(.bounds),
      arrowEdge: .top
    ) {
      ClipRecordDetailPopoverView(clipRecord: clipRecord)
        .environment(appState)
    }
  }

  private var actionsPopoverBinding: Binding<Bool> {
    Binding(
      get: {
        appState.actionsPopoverClipRecordID == clipRecord.id
      },
      set: { isPresented in
        if isPresented {
          appState.showActionsPopover(for: clipRecord)
        } else if appState.actionsPopoverClipRecordID == clipRecord.id {
          appState.hideActionsPopover()
        }
      }
    )
  }

  private var detailPopoverBinding: Binding<Bool> {
    Binding(
      get: {
        appState.detailPopoverClipRecordID == clipRecord.id
      },
      set: { isPresented in
        if isPresented {
          appState.showDetailPopover(for: clipRecord)
        } else if appState.detailPopoverClipRecordID == clipRecord.id {
          appState.hideDetailPopover()
        }
      }
    )
  }

  private func paste(_ record: ClipRecord) {
    Services.shared.pasteService.paste(record)
  }

  private var cardShadowOpacity: Double {
    colorScheme == .dark ? 0.24 : 0.06
  }

  private func selectCard() {
    appState.selectClipRecord(clipRecord)
  }
}
