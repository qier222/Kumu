import Logging
import SwiftData
import SwiftUI

public struct HorizontalBottomBar: View {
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

        Button(action: {
          print("➕ Create Space Button pressed")
        }) {
          Image(systemName: "magnifyingglass")
            .foregroundColor(.primary)
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .frame(width: 36, height: 36, alignment: .center)
        .cornerRadius(99)
        .shadow(color: .black.opacity(0.1), radius: 8)

        // Menu Button
        Button(action: {
          print("➕ Create Space Button pressed")
        }) {
          Image(systemName: "ellipsis")
            .foregroundColor(.primary)
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .frame(width: 36, height: 36, alignment: .center)
        .cornerRadius(99)
        .shadow(color: .black.opacity(0.1), radius: 8)
      }
      .frame(width: .infinity, alignment: .trailing)
    }
    .padding(8)
  }
}
