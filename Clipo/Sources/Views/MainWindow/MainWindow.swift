import AppKit
import SwiftData
import SwiftUI

public struct MainWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var items: [ClipRecord]
  @Environment(AppState.self) private var appState
  @AppStorage(Preferences.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public init() {}

  public var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom
    let axes: Axis.Set = isHorizontal ? .horizontal : .vertical

    ScrollView(axes, showsIndicators: false) {
      if isHorizontal {
        LazyHStack(spacing: 8) {
          ForEach(items, id: \.id) { item in
            cardView(for: item)
          }
        }
        .padding(8)
      } else {
        LazyVStack(spacing: 8) {
          ForEach(items, id: \.id) { item in
            cardView(for: item)
          }
        }
        .padding(8)
      }
    }
    .background(.clear)
    .background(
      VisualEffectView(material: .menu, blendingMode: .behindWindow)
    )
    .cornerRadius(26)
    .onChange(of: panelDockEdge) { oldValue, newValue in
      appState.mainWindowManager.updateWindowFrameForDockEdgeChange()
    }
    .preferredColorScheme(.light)
  }

  @ViewBuilder
  private func cardView(for item: ClipRecord) -> some View {
    if item.type == .image {
      ImageCardView(clipboardItem: item)
    } else {
      TextCardView(clipboardItem: item)
    }
  }
}
