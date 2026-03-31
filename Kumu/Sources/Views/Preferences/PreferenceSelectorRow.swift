import SwiftUI

struct PreferenceSelectorRow<Value: Hashable>: View {
  var title: String
  @Binding var selection: Value
  var options: [Value]
  var displayName: (Value) -> String

  init(
    title: String,
    selection: Binding<Value>,
    options: [Value],
    displayName: @escaping (Value) -> String = { String(describing: $0) }
  ) {
    self.title = title
    self._selection = selection
    self.options = options
    self.displayName = displayName
  }

  var body: some View {
    HStack {
      Text(title)
        .foregroundColor(.primary)

      Spacer()

      Picker("", selection: $selection) {
        ForEach(options, id: \.self) { value in
          Text(displayName(value)).tag(value)
        }
      }
      .pickerStyle(.menu)
      .labelsHidden()
    }
    .frame(height: 36)
  }
}
