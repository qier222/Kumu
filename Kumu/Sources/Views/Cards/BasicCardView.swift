import SwiftUI
import Logging

struct BasicCardView<Content: View>: View {
  let clipRecord: ClipRecord
  let content: Content
  private let logger = Logger(label: Constants.loggerLabel("basic-card-view"))
  @Environment(\.colorScheme) private var colorScheme
  @Environment(AppState.self) private var appState

  init(clipRecord: ClipRecord, @ViewBuilder content: () -> Content) {
    self.clipRecord = clipRecord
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
    .overlay(
      RoundedRectangle(cornerRadius: 20)
        .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 2)
    )
    .background(
      RightMouseDownMonitor {
        selectCard()
      }
    )
    .contentShape(RoundedRectangle(cornerRadius: 20))
    .contextMenu {
      CardContextMenu(clipRecord: clipRecord)
    }
    .onTapGesture {
      selectCard()
    }
    .simultaneousGesture(doubleTapGesture)
  }

  private var doubleTapGesture: some Gesture {
    TapGesture(count: 2)
      .onEnded {
        selectCard()
        paste(clipRecord)
      }
  }

  private func paste(_ record: ClipRecord) {
    Services.shared.pasteService.paste(record)
  }

  private func selectCard() {
    appState.selectClipRecord(clipRecord)
  }
}
