import SwiftUI

struct PreferenceToggleRow: View {
  var title: String
  @Binding var isOn: Bool

  var body: some View {
    HStack {
      Text(title)
        .foregroundColor(.primary)

      Spacer()

      Toggle("", isOn: $isOn)
        .toggleStyle(SwitchToggleStyle())
        .controlSize(.mini)
        .labelsHidden()
    }.frame(height: 36)
  }
}
