import Observation
import SwiftUI

@Observable
class EmojiPickerState {
  var query: String = ""
  var selectedCategory: EmojiCategory = .smileys
  var searchResults: [String] = []
}

enum EmojiCategory: String, CaseIterable, Identifiable {
  case smileys
  case animals
  case food
  case activity
  case travel
  case objects
  case symbols
  case flags

  var id: String { rawValue }
}

private struct EmojiCategoryItem: Identifiable {
  let id: EmojiCategory
  let title: String
  let icon: String
  let emojis: [String]
}

struct EmojiPickerView: View {
  var onPick: ((String) -> Void)? = nil
  @State private var state = EmojiPickerState()
  @State private var scrollCategory: EmojiCategory?
  @FocusState private var isSearchFocused: Bool

  private let gridColumns = Array(
    repeating: GridItem(.flexible(), spacing: 8, alignment: .center),
    count: 6
  )

  var body: some View {
    VStack(spacing: 0) {
      if state.query.isEmpty {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(allCategories) { (category: EmojiCategoryItem) in
              VStack(alignment: .leading, spacing: 0) {
                Text(category.title)
                  .font(.headline)
                  .foregroundStyle(.secondary)
                  .padding(.horizontal, 12)
                  .padding(.bottom, 8)
                LazyVGrid(columns: gridColumns, spacing: 6) {
                  ForEach(category.emojis, id: \.self) { emoji in
                    Text(emoji)
                      .font(.system(size: 32))
                      .frame(width: 36, height: 36)
                      .contentShape(Rectangle())
                      .onTapGesture { onPick?(emoji) }
                  }
                }
                .padding(.horizontal, 12)
              }.id(category.id)
            }
          }
          .scrollTargetLayout()
        }
        .scrollPosition(id: $scrollCategory, anchor: .top)
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.vertical, 12, for: .scrollContent)
        .onChange(of: scrollCategory) { _, newValue in
          if state.query.isEmpty, let newValue {
            state.selectedCategory = newValue
          }
        }
      } else {
        ScrollView {
          LazyVGrid(columns: gridColumns, spacing: 0) {
            ForEach(state.searchResults, id: \.self) { emoji in
              Text(emoji)
                .font(.system(size: 32))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
                .onTapGesture { onPick?(emoji) }
            }
          }
          .padding(12)
        }
      }
    }
    .safeAreaBar(
      edge: .top,
      content: {
        searchBar
      }
    )
    .safeAreaBar(
      edge: .bottom,
      content: {
        bottomCategoryBar { category in
          state.query = ""
          state.selectedCategory = category
          scrollCategory = category
        }
      }
    )
    .onAppear {
      EmojiPicker.preloadKeywordsIfNeeded()
    }
  }

  private var searchBar: some View {
    @Bindable var bindableState = state
    return VStack {
      HStack(spacing: 6) {
        Image(systemName: "magnifyingglass")
          .foregroundStyle(.secondary)
        TextField("搜索", text: $bindableState.query)
          .textFieldStyle(.plain)
          .focused($isSearchFocused)
          .onChange(of: bindableState.query) { _, newValue in
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
              state.searchResults = []
            } else {
              let currentQuery = trimmed
              EmojiPicker.searchAsync(keyword: currentQuery) { results in
                if state.query.trimmingCharacters(in: .whitespacesAndNewlines) == currentQuery {
                  state.searchResults = results
                }
              }
            }
          }
        if !state.query.isEmpty {
          Button(action: {
            state.query = ""
            state.searchResults = []
          }) {
            Image(systemName: "xmark.circle.fill")
              .foregroundStyle(.secondary)
          }
          .buttonStyle(.plain)
        }
      }
      .padding(8)
      .background(Color.secondary.opacity(0.12))
      .clipShape(.capsule)
      .overlay(
        Capsule()
          .stroke(isSearchFocused ? Color.accentColor.opacity(0.5) : .clear, lineWidth: 4)
      )
    }.padding(12)
  }

  private func bottomCategoryBar(onTap: @escaping (EmojiCategory) -> Void) -> some View {
    HStack(spacing: 6, ) {
      ForEach(allCategories) { (category: EmojiCategoryItem) in
        let isSelected = state.selectedCategory == category.id && state.query.isEmpty
        Button(action: { onTap(category.id) }) {
          Image(systemName: category.icon)
            .font(.system(size: 13))
            .frame(maxWidth: .infinity)
            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
      }
    }.padding(12)
  }
}

extension EmojiPickerView {
  fileprivate var allCategories: [EmojiCategoryItem] {
    [
      .init(
        id: .smileys, title: "表情符号与人物", icon: "face.smiling",
        emojis: EmojiData.smileysAndPeople),
      .init(id: .animals, title: "动物与自然", icon: "leaf", emojis: EmojiData.animalsAndNature),
      .init(id: .food, title: "食物与饮料", icon: "fork.knife", emojis: EmojiData.foodAndDrink),
      .init(id: .activity, title: "活动", icon: "soccerball", emojis: EmojiData.activity),
      .init(id: .travel, title: "旅行与地点", icon: "car", emojis: EmojiData.travelAndPlaces),
      .init(id: .objects, title: "物品", icon: "lightbulb", emojis: EmojiData.objects),
      .init(id: .symbols, title: "符号", icon: "heart", emojis: EmojiData.symbols),
      .init(id: .flags, title: "旗帜", icon: "flag", emojis: EmojiData.flags),
    ]
  }
}
