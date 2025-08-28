import SwiftUI

public struct VerticalBottomBar: View {
  @State private var isPanelVisible = false

  public init() {}

  public var body: some View {
    // Main Controls
    HStack {
      // Space Switcher
      Button(action: {
        print("🔄 Space Switcher clicked")
        withAnimation(.easeInOut(duration: 0.2)) {
          isPanelVisible.toggle()
        }
      }) {
        HStack {
          Text("Switcher")
            .foregroundColor(.primary)
            .font(.system(size: 13, weight: .semibold))
        }
        .frame(maxWidth: .infinity, maxHeight: 36, alignment: .leading)
      }
      .buttonStyle(.plain)
      .frame(maxWidth: .infinity, maxHeight: 36, alignment: .leading)
      .glassEffect(.regular.interactive(), in: .capsule)

      // Plus Button
      Button(action: {
        print("🔘 Menu Button pressed")
      }) {
        Image(systemName: "plus")
          .foregroundColor(.primary)
          .font(.system(size: 13, weight: .semibold))
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
      }
      .buttonStyle(.glass)
      .frame(width: 36, height: 36, alignment: .center)
      .cornerRadius(99)
      .shadow(color: .black.opacity(0.1), radius: 8)
    }
    .padding(8)
    .frame(width: .infinity, alignment: .leading)
    .overlay(
      // Space Switcher Panel
      Group {
        if isPanelVisible {
          VStack {
            HStack {
              Text("All")
                .foregroundColor(.primary)
                .font(.system(size: 13, weight: .semibold))
            }
            .frame(maxWidth: .infinity, maxHeight: 36, alignment: .leading)
          }
          .frame(width: 200, height: 52)
          .padding(8)
          .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
          .transition(.opacity.combined(with: .move(edge: .top)))
        }
      }
      .offset(y: -70),  // 将 Panel 向上偏移，不占用内部空间
      alignment: .topLeading
    )
  }
}
