import SwiftUI

public struct VerticalTopBar: View {
  public init() {}

  public var body: some View {
    VStack {

      HStack {
        // Search box
        // Button(action: {
        //   print("🔘 Menu Button pressed")
        // }) {
        //   Image(systemName: "magnifyingglass")
        //     .foregroundColor(.primary)
        //     .font(.system(size: 13, weight: .semibold))
        //     .frame(maxHeight: .infinity, alignment: .leading)

        //   Text("Search")
        //     .foregroundColor(.primary)
        //     .font(.system(size: 13, weight: .regular))
        //     .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        // }
        // .buttonStyle(.glass)
        // .frame(height: 36)
        // .frame(maxWidth: .infinity, alignment: .leading)
        // .cornerRadius(99)
        // .shadow(color: .black.opacity(0.1), radius: 8)

        // Search Button
        Button(action: {
          print("🔘 Menu Button pressed")
        }) {
          Image(systemName: "magnifyingglass")
            .foregroundColor(.primary)
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .buttonStyle(.glass)
        .frame(width: 36, height: 36, alignment: .center)
        .cornerRadius(99)
        .shadow(color: .black.opacity(0.1), radius: 8)

        // Search Box
        // HStack {
        //   Image(systemName: "magnifyingglass")
        //     .foregroundColor(.primary)
        //     .font(.system(size: 13, weight: .semibold))
        //   Text("Search")
        //     .foregroundColor(.primary)
        //     .font(.system(size: 13, weight: .regular))
        // }
        // .padding(.horizontal, 10)
        // .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        // .glassEffect(.regular, in: .capsule)

        Spacer()

        // Menu Button
        Button(action: {
          print("🔘 Menu Button pressed")
        }) {
          Image(systemName: "ellipsis")
            .foregroundColor(.primary)
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .buttonStyle(.glass)
        .frame(width: 36, height: 36, alignment: .center)
        .cornerRadius(99)
        .shadow(color: .black.opacity(0.1), radius: 8)

      }.frame(width: 248, height: 36, alignment: .leading)
    }
    .frame(maxWidth: .infinity)
    .padding(8)
  }
}
