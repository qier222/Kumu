import Defaults
import Logging
import SwiftUI

public struct UserDefaultsWindow: View {
  private let logger = Logger(label: Constants.loggerLabel("userdefaults-window"))

  private struct Item: Identifiable {
    let key: String
    let typeName: String
    let valueDescription: String
    var id: String { key }
  }

  @State private var items: [Item] = []
  @State private var searchText: String = ""

  public init() {}

  public var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 12) {
        TextField("搜索键或值", text: $searchText)
          .textFieldStyle(.roundedBorder)

        Spacer()
        Button("刷新") { loadItems() }
        Text("共 \(filteredItems.count) 项")
          .font(.caption)
          .foregroundColor(.secondary)
      }

      Divider()

      Table(filteredItems) {
        TableColumn("键") { item in
          Text(item.key)
            .lineLimit(1)
            .help(item.key)
        }

        TableColumn("类型") { item in
          Text(item.typeName)
            .foregroundColor(.secondary)
        }

        TableColumn("值") { item in
          Text(item.valueDescription)
            .lineLimit(1)
            .help(item.valueDescription)
        }
      }
    }
    .padding(16)
    .frame(minWidth: 800, minHeight: 600)
    .onAppear {
      logger.info("🔎 打开 UserDefaults 浏览窗口")
      loadItems()
    }
  }

  private var filteredItems: [Item] {
    guard !searchText.isEmpty else { return items }
    let query = searchText.lowercased()
    return items.filter {
      $0.key.lowercased().contains(query) || $0.valueDescription.lowercased().contains(query)
    }
  }

  private func loadItems() {
    let domain: [String: Any]
    if let bundleID = Bundle.main.bundleIdentifier,
      let persistent = UserDefaults.standard.persistentDomain(forName: bundleID)
    {
      domain = persistent
    } else {
      domain = UserDefaults.standard.dictionaryRepresentation()
    }

    let mapped: [Item] =
      domain
      .filter { key, _ in !key.hasPrefix("NSSplitView") && !key.hasPrefix("NSWindow") }
      .map { key, value in
        Item(
          key: key,
          typeName: String(describing: type(of: value)),
          valueDescription: describe(value)
        )
      }
      .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }

    items = mapped
    logger.info("🧾 加载 UserDefaults 完成，共 \(mapped.count) 项")
  }

  private func describe(_ value: Any) -> String {
    if let scalar = tryDescribeScalar(value) { return scalar }
    if let collection = tryDescribeCollection(value) { return collection }
    return String(describing: value)
  }

  private func tryDescribeScalar(_ value: Any) -> String? {
    if let v = value as? String { return v }
    if let v = value as? Bool { return v ? "true" : "false" }
    if let v = value as? Int { return String(v) }
    if let v = value as? Double { return String(v) }
    if let v = value as? Float { return String(v) }
    if let v = value as? Date { return v.formatted(date: .abbreviated, time: .shortened) }
    if let v = value as? Data {
      if let s = String(data: v, encoding: .utf8), !s.isEmpty { return s }
      return "<Data \(v.count) bytes>"
    }
    return nil
  }

  private func tryDescribeCollection(_ value: Any) -> String? {
    if let v = value as? [Any] {
      return "[\(v.count)] \(v.map { String(describing: $0) }.joined(separator: ", "))"
    }
    if let v = value as? [String: Any] {
      return "{\(v.count)} \(v.map { "\($0): \($1)" }.joined(separator: ", "))"
    }
    return nil
  }
}
