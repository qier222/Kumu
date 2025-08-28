import SwiftUI

struct PlaygroundWindow: View {
  private let items: [String] = (0..<100).map { _ in
    PlaygroundWindow.randomText(length: Int.random(in: 50...100))
  }

  var body: some View {
    // ScrollView {
    //   LazyVStack(alignment: .leading, spacing: 8) {
    //     ForEach(items.indices, id: \.self) { index in
    //       Text(items[index])
    //         .lineLimit(1)
    //         .truncationMode(.tail)
    //         .frame(maxWidth: .infinity, alignment: .leading)
    //         .padding(.horizontal, 12)
    //         .padding(.vertical, 8)
    //     }
    //   }
    // }
    // .scrollEdgeEffectStyle(.automatic, for: .all)
    // .frame(maxHeight: 520)
    // .safeAreaBar(
    //   edge: .bottom,
    //   content: {
    //     Text("Bottom")
    //   }
    // )
    // .safeAreaBar(
    //   edge: .top,
    //   content: {
    //     Text("Top")
    //   })

    ClipRecordListView()

  }

  private static func randomText(length: Int) -> String {
    let base =
      "Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. "
    var result = ""
    while result.count < length {
      result += base
    }
    if result.count > length {
      let endIndex = result.index(result.startIndex, offsetBy: length)
      result = String(result[..<endIndex])
    }
    return result
  }
}
