import SwiftUI

public struct HorizontalToolbar: View {
  public init() {}

  public var body: some View {
    HStack {
      // Left part
      SpaceTabBar()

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
