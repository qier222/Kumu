import SwiftUI

struct PlaygroundWindow: View {
  var body: some View {
    VStack {
      EmojiPickerView()
    }
    .frame(width: 318, height: 460)
    .border(.gray, width: 1)
  }
}
