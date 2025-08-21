import SwiftUI

public struct VerticalTopBar: View {
  public init() {}

  public var body: some View {
    HStack {
      Button(action: {
        print("🔘 Button pressed")
      }) {
        Image(systemName: "ellipsis")
          .resizable()
          .scaledToFit()
          .frame(width: 18, height: 18)
          .padding(8)
        //   .glassEffect(.clear, in: .circle)
      }
      //   .clipShape(Circle())
      //   .contentShape(Circle())
      //   .buttonStyle(.glassProminent)
      .buttonStyle(.glassProminent)
      .shadow(radius: 10)

      Spacer()
    }
    .frame(maxWidth: .infinity)
    .padding(8)
  }
}
