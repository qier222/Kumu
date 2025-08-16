import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func rgbStringToColor(_ rgbString: String) -> Color? {
    // rgba(255, 0, 0, 0.5)
    // rgb(255 0 0 / 0.5)
    // rgb(100% 50% 25%)
    // rgba(100% 50% 25% / 50%)
    // argb(0.5, 255, 0, 0)  (A,R,G,B)

    let original = rgbString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("rgb(") || lowered.hasPrefix("rgba(") || lowered.hasPrefix("argb("),
      lowered.hasSuffix(")")
    else { return nil }

    let isARGB = lowered.hasPrefix("argb(")

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else {
      return nil
    }
    let inside = String(original[original.index(after: start)..<end])

    func parseRgbComponent(_ token: String) -> Double? {
      let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.hasSuffix("%") {
        let numberString = trimmed.dropLast()
        guard let percentValue = Double(numberString) else { return nil }
        return ColorUtils.clampUnit(percentValue / 100.0)
      }
      guard let numericValue = Double(trimmed) else { return nil }
      if numericValue > 1.0 { return ColorUtils.clampUnit(min(numericValue, 255.0) / 255.0) }
      return ColorUtils.clampUnit(numericValue)
    }

    func parseAlpha(_ token: String) -> Double? {
      return ColorUtils.parseAlphaUnit(token).map { ColorUtils.clampUnit($0) }
    }

    // Support both comma-separated and CSS4 space+slash syntax
    let hasComma = inside.contains(",")
    if hasComma {
      // Comma separated
      let parts = inside.split(separator: ",").map {
        String($0).trimmingCharacters(in: .whitespaces)
      }
      if isARGB {
        guard parts.count == 4 else { return nil }
        guard let alphaValue = parseAlpha(parts[0]),
          let redValue = parseRgbComponent(parts[1]),
          let greenValue = parseRgbComponent(parts[2]),
          let blueValue = parseRgbComponent(parts[3])
        else { return nil }
        return Color(red: redValue, green: greenValue, blue: blueValue, opacity: alphaValue)
      } else {
        guard parts.count == 3 || parts.count == 4 else { return nil }
        guard let redValue = parseRgbComponent(parts[0]),
          let greenValue = parseRgbComponent(parts[1]),
          let blueValue = parseRgbComponent(parts[2])
        else { return nil }
        let alphaValue = parts.count == 4 ? (parseAlpha(parts[3]) ?? 1.0) : 1.0
        return Color(red: redValue, green: greenValue, blue: blueValue, opacity: alphaValue)
      }
    } else {
      // Space separated, optional "/ alpha"
      let slashSplit = inside.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
      let basePart = String(slashSplit.first ?? "")
      let alphaPart = slashSplit.count == 2 ? String(slashSplit[1]) : nil
      let baseTokens = basePart.split(whereSeparator: { $0.isWhitespace }).map { String($0) }

      if isARGB {
        guard baseTokens.count == 4 else { return nil }
        guard let alphaValue = parseAlpha(baseTokens[0]),
          let redValue = parseRgbComponent(baseTokens[1]),
          let greenValue = parseRgbComponent(baseTokens[2]),
          let blueValue = parseRgbComponent(baseTokens[3])
        else { return nil }
        return Color(red: redValue, green: greenValue, blue: blueValue, opacity: alphaValue)
      } else {
        guard baseTokens.count == 3 || baseTokens.count == 4 else { return nil }
        guard let redValue = parseRgbComponent(baseTokens[0]),
          let greenValue = parseRgbComponent(baseTokens[1]),
          let blueValue = parseRgbComponent(baseTokens[2])
        else { return nil }
        var alphaValue: Double = 1.0
        if let alphaPart = alphaPart {
          alphaValue = parseAlpha(alphaPart) ?? 1.0
        } else if baseTokens.count == 4 {
          alphaValue = parseAlpha(baseTokens[3]) ?? 1.0
        }
        return Color(red: redValue, green: greenValue, blue: blueValue, opacity: alphaValue)
      }
    }
  }
}
