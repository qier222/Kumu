import AppKit
import SwiftData
import SwiftUI

public struct MainWindow: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var items: [ClipRecord]
  @Environment(AppState.self) private var appState

  public init() {}

  private func openPreferences() {
    NSApp.sendAction(#selector(AppDelegate.showPreferencesWindow(_:)), to: nil, from: nil)
  }

  public var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(spacing: 8) {
          ForEach(items) { item in
            if item.type == .image {
              ImageCardView(clipboardItem: item)
            } else {
              TextCardView(clipboardItem: item)
            }
          }
        }
        .padding(8)
      }
      .background(.clear)
      .scrollIndicators(.hidden)
    }
    .background(
      VisualEffectView(material: .menu, blendingMode: .behindWindow)
    )
    // .background(.white.opacity(0.1))
    .cornerRadius(26)
    .preferredColorScheme(.light)
  }
}

struct MainWindow_Previews: PreviewProvider {
  static var previews: some View {
    MainWindow()
  }
}
