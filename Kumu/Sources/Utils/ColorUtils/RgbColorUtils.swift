import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func rgbStringToColor(_ rgbString: String) -> Color? {
    let original = rgbString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    let isARGB = lowered.hasPrefix("argb(")
    guard lowered.hasPrefix("rgb(") || lowered.hasPrefix("rgba(") || isARGB,
      lowered.hasSuffix(")")
    else { return nil }

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else {
      return nil
    }
    let inside = String(original[original.index(after: start)..<end])

    func parseRgbComponent(_ token: String) -> Double? {
      let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.hasSuffix("%") {
        let percentText = String(trimmed.dropLast())
        guard let percentValue = Double(percentText) else { return nil }
        return max(0, min(100, percentValue)) / 100.0
      }

      guard let numericValue = Double(trimmed) else { return nil }
      let clampedValue = max(0, min(255, numericValue))
      return clampedValue / 255.0
    }

    func parseAlphaComponent(_ token: String) -> Double? {
      let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.hasSuffix("%") {
        let percentText = String(trimmed.dropLast())
        guard let percentValue = Double(percentText) else { return nil }
        return max(0, min(100, percentValue)) / 100.0
      }

      guard let numericValue = Double(trimmed) else { return nil }
      return max(0, min(1, numericValue))
    }

    func tokenize(_ string: String) -> [String] {
      string.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map { String($0) }
    }

    let parts = inside.split(separator: "/", maxSplits: 1).map { String($0) }
    var tokens = tokenize(parts[0])
    if parts.count == 2 {
      let alphaTokens = tokenize(parts[1])
      guard alphaTokens.count == 1 else { return nil }
      tokens.append(alphaTokens[0])
    }

    if isARGB {
      guard tokens.count == 4,
        let alphaValue = parseAlphaComponent(tokens[0]),
        let redValue = parseRgbComponent(tokens[1]),
        let greenValue = parseRgbComponent(tokens[2]),
        let blueValue = parseRgbComponent(tokens[3])
      else { return nil }
      return Color(red: redValue, green: greenValue, blue: blueValue, opacity: alphaValue)
    } else if tokens.count == 3 {
      guard let redValue = parseRgbComponent(tokens[0]),
        let greenValue = parseRgbComponent(tokens[1]),
        let blueValue = parseRgbComponent(tokens[2])
      else { return nil }
      return Color(red: redValue, green: greenValue, blue: blueValue, opacity: 1.0)
    } else if tokens.count == 4 {
      guard let redValue = parseRgbComponent(tokens[0]),
        let greenValue = parseRgbComponent(tokens[1]),
        let blueValue = parseRgbComponent(tokens[2]),
        let alphaValue = parseAlphaComponent(tokens[3])
      else { return nil }
      return Color(red: redValue, green: greenValue, blue: blueValue, opacity: alphaValue)
    } else {
      return nil
    }
  }
}
