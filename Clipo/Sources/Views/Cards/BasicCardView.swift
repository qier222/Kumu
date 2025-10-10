import SwiftUI

struct BasicCardView<Content: View>: View {
  let clipRecord: ClipRecord
  let content: Content
  @State private var extraInfo: String? = nil
  @State private var lastTapAt: Date? = nil
  @State private var lastTapLocation: CGPoint? = nil
  @Environment(\.colorScheme) private var colorScheme
  @Environment(AppState.self) private var appState

  init(clipRecord: ClipRecord, @ViewBuilder content: () -> Content) {
    self.clipRecord = clipRecord
    self.content = content()
  }

  var body: some View {

    let isSelected = clipRecord.id == appState.selectedClipRecord?.id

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
    .contextMenu {
      CardContextMenu(clipRecord: clipRecord)
    }
    .gesture(cardTapGesture)
  }

  private func paste(for record: ClipRecord) {
    _ = Services.shared.pasteService.paste(record)
  }

  private func selectCard() {
    appState.selectClipRecord(clipRecord)
  }

  private var cardTapGesture: some Gesture {
    DragGesture(minimumDistance: 0, coordinateSpace: .local)
      .onEnded { value in
        let now = Date()
        let location = value.location

        var isDoubleTap = false
        if let lastAt = lastTapAt, let lastLocation = lastTapLocation {
          if now.timeIntervalSince(lastAt) <= 0.3 {
            let dx = location.x - lastLocation.x
            let dy = location.y - lastLocation.y
            if (dx * dx + dy * dy) <= (6 * 6) {
              isDoubleTap = true
            }
          }
        }

        selectCard()

        if isDoubleTap {
          paste(for: clipRecord)
        }

        lastTapAt = now
        lastTapLocation = location
      }
  }
}
