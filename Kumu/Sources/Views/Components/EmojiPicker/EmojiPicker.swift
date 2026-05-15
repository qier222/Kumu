import Foundation
import Logging

struct EmojiPicker {
  private static let logger = Logger(label: Constants.loggerLabel("emojipicker"))

  private init() {}
  private static var emojiToKeywords: [String: [String]]?
  private static var keywordToEmojis: [String: Set<String>] = [:]
  private static let keywordTermSeparators = CharacterSet.alphanumerics.inverted
  private static let loadQueue = DispatchQueue(
    label: Constants.loggerLabel("emojipicker.load"), qos: .userInitiated)

  static func preloadKeywordsIfNeeded() {
    if emojiToKeywords != nil { return }
    loadQueue.async {
      self.loadKeywordsIfNeededSync()
    }
  }

  private static func findEmojiKeywordsURL() -> URL? {
    if let url = Bundle.main.url(forResource: "EmojiKeywords", withExtension: "json") {
      return url
    }
    for bundle in Bundle.allBundles {
      if let url = bundle.url(forResource: "EmojiKeywords", withExtension: "json") {
        return url
      }
    }
    for bundle in Bundle.allFrameworks {
      if let url = bundle.url(forResource: "EmojiKeywords", withExtension: "json") {
        return url
      }
    }
    return nil
  }

  private static func loadKeywordsIfNeededSync() {
    if emojiToKeywords != nil { return }
    guard let url = findEmojiKeywordsURL() else {
      logger.warning("🧩 EmojiPicker: 未找到 EmojiKeywords.json")
      return
    }
    do {
      let data = try Data(contentsOf: url)
      let dict = try JSONDecoder().decode([String: [String]].self, from: data)
      emojiToKeywords = dict

      var index: [String: Set<String>] = [:]
      for (emoji, words) in dict {
        for word in words {
          let token = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
          if token.isEmpty { continue }
          var set = index[token] ?? []
          set.insert(emoji)
          index[token] = set
        }
      }
      keywordToEmojis = index
      logger.info("🧩 EmojiPicker: 载入关键词完成，共 \(dict.count) 个表情")
    } catch {
      logger.error("🧩 EmojiPicker: 载入失败: \(error.localizedDescription)")
    }
  }

  private static func emojis(for token: String) -> Set<String> {
    let exactTermResults = matchingEmojis { keyword($0, hasExactTerm: token) }
    if !exactTermResults.isEmpty {
      return exactTermResults
    }

    return matchingEmojis { keyword($0, hasTermPrefix: token) }
  }

  private static func matchingEmojis(where matchesKeyword: (String) -> Bool) -> Set<String> {
    var result: Set<String> = []
    let matchedKeys = keywordToEmojis.keys.filter(matchesKeyword)
    for key in matchedKeys {
      if let set = keywordToEmojis[key] {
        result.formUnion(set)
      }
    }
    return result
  }

  private static func keyword(_ keyword: String, hasExactTerm token: String) -> Bool {
    keywordTerms(keyword).contains(token)
  }

  private static func keyword(_ keyword: String, hasTermPrefix token: String) -> Bool {
    keywordTerms(keyword).contains { term in
      term.hasPrefix(token)
    }
  }

  private static func keywordTerms(_ keyword: String) -> [String] {
    keyword
      .components(separatedBy: keywordTermSeparators)
      .filter { !$0.isEmpty }
  }

  static func search(keyword: String) -> [String] {
    let query = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
    if query.isEmpty { return [] }
    if emojiToKeywords == nil { return [] }

    let tokens = query.split(whereSeparator: { $0.isWhitespace }).map { $0.lowercased() }
    if tokens.isEmpty { return [] }

    var sets: [Set<String>] = []
    for token in tokens {
      sets.append(emojis(for: token))
    }

    guard var results = sets.first else { return [] }
    for s in sets.dropFirst() { results.formIntersection(s) }

    var array = Array(results)
    array.sort { lhs, rhs in
      categoryOrder(of: lhs) < categoryOrder(of: rhs)
    }
    return array
  }

  static func searchAsync(keyword: String, completion: @escaping ([String]) -> Void) {
    let query = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
    if query.isEmpty {
      completion([])
      return
    }
    loadQueue.async {
      self.loadKeywordsIfNeededSync()

      let tokens = query.split(whereSeparator: { $0.isWhitespace }).map { $0.lowercased() }
      if tokens.isEmpty {
        DispatchQueue.main.async { completion([]) }
        return
      }

      var sets: [Set<String>] = []
      for token in tokens {
        sets.append(emojis(for: token))
      }

      guard var results = sets.first else {
        DispatchQueue.main.async { completion([]) }
        return
      }
      for s in sets.dropFirst() { results.formIntersection(s) }

      var array = Array(results)
      array.sort { lhs, rhs in
        categoryOrder(of: lhs) < categoryOrder(of: rhs)
      }
      DispatchQueue.main.async { completion(array) }
    }
  }

  private static func categoryOrder(of emoji: String) -> Int {
    if EmojiData.smileysAndPeople.contains(emoji) { return 0 }
    if EmojiData.animalsAndNature.contains(emoji) { return 1 }
    if EmojiData.foodAndDrink.contains(emoji) { return 2 }
    if EmojiData.activity.contains(emoji) { return 3 }
    if EmojiData.travelAndPlaces.contains(emoji) { return 4 }
    if EmojiData.objects.contains(emoji) { return 5 }
    if EmojiData.symbols.contains(emoji) { return 6 }
    if EmojiData.flags.contains(emoji) { return 7 }
    return 8
  }
}
