import SwiftUI

struct PreferenceToggleRow: View {
  var title: String
  @Binding var isOn: Bool

  var body: some View {
    HStack {
      Text(title)
        .foregroundColor(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)

      Spacer()

      Toggle("", isOn: $isOn)
        .toggleStyle(SwitchToggleStyle())
        .controlSize(.mini)
        .labelsHidden()
    }
    .frame(minHeight: 36)
  }
}
