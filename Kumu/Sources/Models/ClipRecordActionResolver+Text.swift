import Foundation

extension ClipRecordActionResolver {
  static func textActions(for record: ClipRecord) -> [ClipRecordAction] {
    guard
      record.type == .text || record.type == .richText || record.type == .link,
      let text = record.text,
      !text.isEmpty
    else {
      return []
    }

    let transformedTextActions:
      [(id: String, title: String, keywords: [String], result: TextActionResult)] =
      [
        (
          id: "text.uppercase",
          title: "Convert to UPPERCASE",
          keywords: ["uppercase", "upper", "case", "text"],
          result: .valid(text.uppercased())
        ),
        (
          id: "text.lowercase",
          title: "Convert to lowercase",
          keywords: ["lowercase", "lower", "case", "text"],
          result: .valid(text.lowercased())
        ),
        (
          id: "text.capitalized",
          title: "Capitalize Words",
          keywords: ["capitalize", "title", "case", "text"],
          result: .valid(text.capitalized)
        ),
        (
          id: "text.sentence_case",
          title: "Sentence case",
          keywords: ["sentence", "case", "text"],
          result: sentenceCase(text)
        ),
        (
          id: "text.camel_case",
          title: "camelCase",
          keywords: ["camel", "case", "text", "identifier"],
          result: camelCase(text)
        ),
        (
          id: "text.pascal_case",
          title: "PascalCase",
          keywords: ["pascal", "case", "text", "identifier"],
          result: pascalCase(text)
        ),
        (
          id: "text.snake_case",
          title: "snake_case",
          keywords: ["snake", "case", "text", "identifier"],
          result: snakeCase(text)
        ),
        (
          id: "text.kebab_case",
          title: "kebab-case",
          keywords: ["kebab", "case", "text", "identifier"],
          result: kebabCase(text)
        ),
        (
          id: "text.constant_case",
          title: "CONSTANT_CASE",
          keywords: ["constant", "case", "text", "identifier"],
          result: constantCase(text)
        ),
        (
          id: "text.trim",
          title: "Trim Whitespace",
          keywords: ["trim", "strip", "whitespace", "text"],
          result: .valid(text.trimmingCharacters(in: .whitespacesAndNewlines))
        ),
        (
          id: "text.base64_encode",
          title: "Base64 Encode",
          keywords: ["base64", "encode", "text"],
          result: .valid(Data(text.utf8).base64EncodedString())
        ),
        (
          id: "text.base64_decode",
          title: "Base64 Decode",
          keywords: ["base64", "decode", "text"],
          result: base64DecodedString(from: text)
        ),
        (
          id: "text.url_encode",
          title: "URL Encode",
          keywords: ["url", "percent", "encode", "text"],
          result: text.addingPercentEncoding(withAllowedCharacters: urlComponentAllowedCharacters)
            .map(TextActionResult.valid) ?? .invalid("Invalid URL encoding result")
        ),
        (
          id: "text.url_decode",
          title: "URL Decode",
          keywords: ["url", "percent", "decode", "text"],
          result: text.removingPercentEncoding.map(TextActionResult.valid)
            ?? .invalid("Invalid percent-encoded text")
        ),
      ]

    return transformedTextActions.map { action in
      let result = action.result
      return ClipRecordAction(
        id: action.id,
        title: action.title,
        keywords: action.keywords,
        output: result.output,
        outputType: .text,
        isOutputValid: result.isValid,
        outputError: result.error
      )
    }
  }

  private static func base64DecodedString(from text: String) -> TextActionResult {
    let compactText = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard
      !compactText.isEmpty,
      let data = Data(base64Encoded: compactText, options: [.ignoreUnknownCharacters])
    else {
      return .invalid("Invalid Base64 text")
    }

    guard let decoded = String(data: data, encoding: .utf8) else {
      return .invalid("Decoded Base64 is not UTF-8 text")
    }

    return .valid(decoded)
  }

  private static func sentenceCase(_ text: String) -> TextActionResult {
    let lowercasedText = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard let first = lowercasedText.first else {
      return .invalid("No text to convert")
    }

    return .valid(String(first).uppercased() + String(lowercasedText.dropFirst()))
  }

  private static func camelCase(_ text: String) -> TextActionResult {
    let words = normalizedCaseWords(from: text)
    guard let first = words.first else {
      return .invalid("No words to convert")
    }

    let tail = words.dropFirst().map(uppercaseFirst).joined()
    return .valid(first + tail)
  }

  private static func pascalCase(_ text: String) -> TextActionResult {
    let words = normalizedCaseWords(from: text)
    guard !words.isEmpty else {
      return .invalid("No words to convert")
    }

    return .valid(words.map(uppercaseFirst).joined())
  }

  private static func snakeCase(_ text: String) -> TextActionResult {
    separatedCase(text, separator: "_", uppercase: false)
  }

  private static func kebabCase(_ text: String) -> TextActionResult {
    separatedCase(text, separator: "-", uppercase: false)
  }

  private static func constantCase(_ text: String) -> TextActionResult {
    separatedCase(text, separator: "_", uppercase: true)
  }

  private static func separatedCase(
    _ text: String,
    separator: String,
    uppercase: Bool
  ) -> TextActionResult {
    let words = normalizedCaseWords(from: text)
    guard !words.isEmpty else {
      return .invalid("No words to convert")
    }

    let output = words.joined(separator: separator)
    return .valid(uppercase ? output.uppercased() : output)
  }

  private static func normalizedCaseWords(from text: String) -> [String] {
    caseWords(from: text).map { $0.lowercased() }
  }

  private static func caseWords(from text: String) -> [String] {
    let separated = text
      .replacingOccurrences(
        of: "([A-Z]+)([A-Z][a-z])",
        with: "$1 $2",
        options: .regularExpression
      )
      .replacingOccurrences(
        of: "([a-z0-9])([A-Z])",
        with: "$1 $2",
        options: .regularExpression
      )

    let regex = try? NSRegularExpression(pattern: "[\\p{L}\\p{N}]+")
    let range = NSRange(separated.startIndex..<separated.endIndex, in: separated)
    return regex?.matches(in: separated, range: range).compactMap { match in
      guard let matchRange = Range(match.range, in: separated) else {
        return nil
      }

      return String(separated[matchRange])
    } ?? []
  }

  private static func uppercaseFirst(_ word: String) -> String {
    guard let first = word.first else {
      return word
    }

    return String(first).uppercased() + String(word.dropFirst())
  }

  private static let urlComponentAllowedCharacters = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
  )
}

private struct TextActionResult {
  let output: String
  let isValid: Bool
  let error: String?

  static func valid(_ output: String) -> TextActionResult {
    TextActionResult(output: output, isValid: true, error: nil)
  }

  static func invalid(_ error: String) -> TextActionResult {
    TextActionResult(output: "", isValid: false, error: error)
  }
}
