import Defaults
import SwiftData
import SwiftUI
import SwiftUIIntrospect

public struct ClipRecordListView: View {
  @Environment(\.modelContext) private var modelContext
  @Query(sort: \ClipRecord.createdAt, order: .reverse)
  private var records: [ClipRecord]
  @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge

  public init() {}

  public var body: some View {
    let isHorizontal = panelDockEdge == .top || panelDockEdge == .bottom

    ScrollView {
      if isHorizontal {
        horizontalList()
      } else {
        verticalList()
      }
    }
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
    }
    .scrollEdgeEffectStyle(.soft, for: .vertical)
    // .safeAreaBar(
    //   edge: .top,
    //   content: {
    //     VerticalTopBar()
    //   }
    // )
    // .safeAreaBar(
    //   edge: .bottom,
    //   content: {
    //     if isHorizontal {
    //       HorizontalBottomBar()
    //     } else {
    //       VerticalBottomBar()
    //     }
    //   }
    // )
    .overlay(alignment: .bottom) {
      if isHorizontal {
        HorizontalBottomBar()
      } else {
        VerticalBottomBar()
      }
    }
  }

  @ViewBuilder
  private func horizontalList() -> some View {
    let columns = Array(
      repeating: GridItem(
        .fixed(UISizes.CardSize.width),
        spacing: UISizes.CardMargin,
        alignment: .topLeading
      ),
      count: MainWindowManager.getHorizontalCardCount()
    )

    LazyVGrid(columns: columns, alignment: .leading, spacing: UISizes.CardMargin) {
      ForEach(records, id: \.id) { record in
        cardView(for: record)
      }
    }
    .padding(.horizontal, UISizes.CardMargin)
    .padding(.vertical, UISizes.CardMargin)
  }

  @ViewBuilder
  private func verticalList() -> some View {
    LazyVStack(spacing: 8) {
      ForEach(records, id: \.id) { record in
        cardView(for: record)
      }
    }
    .padding(.horizontal, UISizes.CardMargin)
  }

  @ViewBuilder
  private func cardView(for clipRecord: ClipRecord) -> some View {
    BasicCardView(clipRecord: clipRecord) {
      if clipRecord.type == .image {
        ImageCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .color {
        ColorCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .link {
        LinkCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .richText {
        TextCardView(clipRecord: clipRecord)
      } else if clipRecord.type == .files {
        FilesCardView(clipRecord: clipRecord)
      } else {
        TextCardView(clipRecord: clipRecord)
      }
    }
  }
}
