import SwiftUI

struct PlaygroundWindow: View {
  var body: some View {
    VStack {
      EmojiPickerView()
    }
    .frame(width: 318, height: 460)
    .overlay(
      RoundedRectangle(cornerRadius: 12)
        .stroke(Color.black, lineWidth: 1)
    )
  }
}
