import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func oklchStringToColor(_ oklchString: String) -> Color? {
    // oklch(50% 0.1 30deg / 0.8)
    let original = oklchString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("oklch("), lowered.hasSuffix(")") else { return nil }

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else { return nil }
    let inside = String(original[original.index(after: start)..<end])

    let slashSplit = inside.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
    let base = String(slashSplit.first ?? "")
    let alphaPart = slashSplit.count == 2 ? String(slashSplit[1]) : nil
    let tokens = base.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map { String($0) }
    guard tokens.count >= 3 else { return nil }

    func parseL(_ t: String) -> Double? { ColorUtils.parsePercent(t) ?? Double(t) }
    func parseC(_ str: String) -> Double? {
      Double(str.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    func parseH(_ t: String) -> Double? { ColorUtils.parseHslHue(t).map { $0 * 2.0 * Double.pi } }

    guard let L = parseL(tokens[0]) else { return nil }
    guard let C = parseC(tokens[1]) else { return nil }
    guard let hRad = parseH(tokens[2]) else { return nil }
    let alpha = alphaPart.flatMap { ColorUtils.parseAlphaUnit($0) } ?? 1.0

    let aComponent = C * cos(hRad)
    let bComponent = C * sin(hRad)
    let rgb = ColorUtils.oklabToSRGB(lightness: L, aComponent: aComponent, bComponent: bComponent)
    return Color(
      red: clampUnit(rgb.red), green: clampUnit(rgb.green), blue: clampUnit(rgb.blue),
      opacity: clampUnit(alpha))
  }
}
