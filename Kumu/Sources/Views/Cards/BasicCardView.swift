import SwiftUI

struct BasicCardView<Content: View>: View {
  let clipRecord: ClipRecord
  let content: Content
  @State private var extraInfo: String? = nil
  @Environment(\.colorScheme) private var colorScheme
  @Environment(AppState.self) private var appState

  init(clipRecord: ClipRecord, @ViewBuilder content: () -> Content) {
    self.clipRecord = clipRecord
    self.content = content()
  }

  var body: some View {
    let isSelected = clipRecord.id == appState.selectedClipRecord?.id
    let baseCard = ZStack(alignment: .topLeading) {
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
    .contentShape(RoundedRectangle(cornerRadius: 20))
    .contextMenu {
      CardContextMenu(clipRecord: clipRecord)
    }
    .onTapGesture {
      selectCard()
    }
    .simultaneousGesture(doubleTapGesture)

    if let dragItemProvider = ClipRecordDragItemProvider.make(for: clipRecord) {
      baseCard.onDrag {
        selectCard()
        Services.shared.mainWindowManager.beginClipRecordDragMonitoring()
        return dragItemProvider
      }
    } else {
      baseCard
    }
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
