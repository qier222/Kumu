import AppKit
import Logging
import SwiftUI

struct KeyValueItem: Identifiable, Hashable {
  let key: String
  let value: String
  var id: String { key }
}

struct KeyValueDetailView: View {
  private let logger = Logger(label: Constants.loggerLabel("keyvaluedetail"))

  let title: String
  let items: [KeyValueItem]

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        Text(title)
          .font(.headline)
        Spacer()
        Button("复制全部") { copyAllText() }
        Button("复制 JSON") { copyAllJSON() }
      }

      if items.isEmpty {
        ContentUnavailableView(
          "未选择行",
          systemImage: "list.bullet",
          description: Text("在左侧选择一行以查看详情")
        )
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 8) {
            ForEach(items) { item in
              HStack(alignment: .top, spacing: 8) {
                Text(item.key)
                  .font(.subheadline)
                  .foregroundColor(.secondary)
                  .frame(width: 140, alignment: .topLeading)
                Text(verbatim: item.value)
                  .font(.body)
                  .textSelection(.enabled)
                  .frame(maxWidth: .infinity, alignment: .leading)
                Button("复制") { copy(item.value) }
              }
              Divider()
            }
          }
        }
      }
    }
    .padding(12)
  }

  private func copy(_ text: String) {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
    PasteboardMarker.mark(pasteboard)
    logger.info("📋 已复制到剪贴板：\(text.prefix(80))")
  }

  private func copyAllText() {
    let text = items.map { "\($0.key): \($0.value)" }.joined(separator: "\n")
    copy(text)
  }

  private func copyAllJSON() {
    let dict = Dictionary(uniqueKeysWithValues: items.map { ($0.key, $0.value) })
    let data = try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted])
    if let data, let json = String(data: data, encoding: .utf8) {
      copy(json)
    } else {
      copyAllText()
    }
  }
}
