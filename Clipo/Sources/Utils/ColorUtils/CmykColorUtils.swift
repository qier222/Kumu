import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func cmykStringToColor(_ cmykString: String) -> Color? {
    // cmyk(0, 100, 100, 0)
    // cmyk(0% 100% 100% 0% / 50%)
    let original = cmykString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("cmyk("), lowered.hasSuffix(")") else { return nil }

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else { return nil }
    let inside = String(original[original.index(after: start)..<end])

    func parseComponent(_ token: String) -> Double? {
      let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
      if let percentValue = ColorUtils.parsePercent(trimmed) {
        return ColorUtils.clampUnit(percentValue)
      }
      guard let numericValue = Double(trimmed) else { return nil }
      if numericValue > 1.0 { return ColorUtils.clampUnit(min(numericValue, 100.0) / 100.0) }
      return ColorUtils.clampUnit(numericValue)
    }

    func parseAlpha(_ token: String) -> Double? { ColorUtils.parseAlphaUnit(token) }

    let hasComma = inside.contains(",")
    let tokens: [String]
    let alphaToken: String?
    if hasComma {
      let parts = inside.split(separator: ",").map {
        String($0).trimmingCharacters(in: .whitespaces)
      }
      guard parts.count == 4 || parts.count == 5 else { return nil }
      tokens = Array(parts.prefix(4))
      alphaToken = parts.count == 5 ? parts[4] : nil
    } else {
      let slashSplit = inside.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
      let base = String(slashSplit.first ?? "")
      tokens = base.split(whereSeparator: { $0.isWhitespace }).map { String($0) }
      alphaToken = slashSplit.count == 2 ? String(slashSplit[1]) : nil
      guard tokens.count == 4 else { return nil }
    }

    guard let cyan = parseComponent(tokens[0]),
      let magenta = parseComponent(tokens[1]),
      let yellow = parseComponent(tokens[2]),
      let keyBlack = parseComponent(tokens[3])
    else { return nil }

    let alphaValue = alphaToken.flatMap { parseAlpha($0) } ?? 1.0

    let redComponent = (1.0 - cyan) * (1.0 - keyBlack)
    let greenComponent = (1.0 - magenta) * (1.0 - keyBlack)
    let blueComponent = (1.0 - yellow) * (1.0 - keyBlack)

    return Color(
      red: clampUnit(redComponent),
      green: clampUnit(greenComponent),
      blue: clampUnit(blueComponent),
      opacity: clampUnit(alphaValue)
    )
  }
}
