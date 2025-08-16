import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func oklabStringToColor(_ oklabString: String) -> Color? {
    // oklab(50% 0.1 0.1 / 0.7)
    let original = oklabString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("oklab("), lowered.hasSuffix(")") else { return nil }

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else { return nil }
    let inside = String(original[original.index(after: start)..<end])

    let slashSplit = inside.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
    let base = String(slashSplit.first ?? "")
    let alphaPart = slashSplit.count == 2 ? String(slashSplit[1]) : nil
    let tokens = base.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map { String($0) }
    guard tokens.count >= 3 else { return nil }

    func parseL(_ t: String) -> Double? {
      if let p = ColorUtils.parsePercent(t) { return p }
      return Double(t)
    }
    func parseComponent(_ str: String) -> Double? {
      Double(str.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    guard let L = parseL(tokens[0]), let a = parseComponent(tokens[1]),
      let b = parseComponent(tokens[2])
    else { return nil }
    let alpha = alphaPart.flatMap { ColorUtils.parseAlphaUnit($0) } ?? 1.0

    let rgb = ColorUtils.oklabToSRGB(lightness: L, aComponent: a, bComponent: b)
    return Color(
      red: clampUnit(rgb.red), green: clampUnit(rgb.green), blue: clampUnit(rgb.blue),
      opacity: clampUnit(alpha))
  }
}
