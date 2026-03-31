import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func labStringToColor(_ labString: String) -> Color? {
    // lab(50% 0 0 / 0.5)
    let original = labString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("lab("), lowered.hasSuffix(")") else { return nil }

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
      let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
      if let p = ColorUtils.parsePercent(s) { return p * 100.0 }
      return Double(s)
    }

    func parseAB(_ str: String) -> Double? {
      Double(str.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    guard let L = parseL(tokens[0]), let aVal = parseAB(tokens[1]), let bVal = parseAB(tokens[2])
    else { return nil }
    let alpha = alphaPart.flatMap { ColorUtils.parseAlphaUnit($0) } ?? 1.0

    let rgb = ColorUtils.labToSRGB(lightness: L, aComponent: aVal, bComponent: bVal)
    return Color(
      red: clampUnit(rgb.red), green: clampUnit(rgb.green), blue: clampUnit(rgb.blue),
      opacity: clampUnit(alpha))
  }
}
