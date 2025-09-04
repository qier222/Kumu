import Logging
import SwiftData
import SwiftUI

public struct HorizontalToolbar: View {
  private let logger = Logger(label: "com.getclipo.horizontal-bottom-bar")
  @Query(sort: \ClipSpace.createdAt, order: .forward) private var availableSpaces: [ClipSpace]
  @Environment(AppState.self) private var appState

  public init() {}

  public var body: some View {
    HStack {
      // Left part
      HStack {
        SpaceTabBar()
        NewSpaceButton()
      }
      .frame(width: .infinity, alignment: .leading)

      // Right part
      HStack {
        Spacer()
        SearchBox()
        MainWindowMenuButton()
      }
      .frame(width: .infinity, alignment: .trailing)
    }
    .padding(8)
  }
}
