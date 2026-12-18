import Foundation

struct ClipRecordAction: Identifiable, Hashable {
  let id: String
  let title: String
  let keywords: [String]
  let output: String
  let outputType: ClipRecordType
  let colorFormat: ColorFormat?
  let isOutputValid: Bool
  let outputError: String?

  init(
    id: String,
    title: String,
    keywords: [String],
    output: String,
    outputType: ClipRecordType,
    colorFormat: ColorFormat? = nil,
    isOutputValid: Bool = true,
    outputError: String? = nil
  ) {
    self.id = id
    self.title = title
    self.keywords = keywords
    self.output = output
    self.outputType = outputType
    self.colorFormat = colorFormat
    self.isOutputValid = isOutputValid
    self.outputError = outputError
  }

  func matches(_ query: String) -> Bool {
    matchScore(for: query) != nil
  }

  func matchScore(for query: String) -> Int? {
    let tokens =
      query
      .split(whereSeparator: \.isWhitespace)
      .map { String($0).lowercased() }

    guard !tokens.isEmpty else {
      return 0
    }

    var score = 0
    for token in tokens {
      guard let tokenScore = matchScore(forToken: token) else {
        return nil
      }
      score += tokenScore
    }

    return score
  }

  private func matchScore(forToken token: String) -> Int? {
    let titleWords =
      title
      .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
      .map { String($0).lowercased() }
    let normalizedID = id.lowercased()
    let idSuffix = normalizedID.split(separator: ".").last.map(String.init)
    let normalizedOutput = output.lowercased()
    let normalizedKeywords = keywords.map { $0.lowercased() }

    if idSuffix == token || titleWords.contains(token) {
      return 0
    }
    if normalizedOutput.hasPrefix("\(token)(") {
      return 1
    }
    if normalizedKeywords.contains(token) {
      return 2
    }
    if title.lowercased().localizedStandardContains(token) {
      return 3
    }
    if normalizedOutput.localizedStandardContains(token) {
      return 4
    }
    if normalizedKeywords.joined(separator: " ").localizedStandardContains(token) {
      return 5
    }

    return nil
  }
}

enum ClipRecordActionResolver {
  static func actions(for record: ClipRecord) -> [ClipRecordAction] {
    textActions(for: record) + colorActions(for: record)
  }

  static func hasActions(for record: ClipRecord) -> Bool {
    !actions(for: record).isEmpty
  }

  static func filteredActions(for record: ClipRecord, query: String) -> [ClipRecordAction] {
    actions(for: record)
      .enumerated()
      .compactMap { index, action -> (index: Int, action: ClipRecordAction, score: Int)? in
        guard let score = action.matchScore(for: query) else {
          return nil
        }

        return (index, action, score)
      }
      .sorted {
        if $0.score == $1.score {
          return $0.index < $1.index
        }

        return $0.score < $1.score
      }
      .map(\.action)
  }
}
