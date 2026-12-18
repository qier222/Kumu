import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func lchStringToColor(_ lchString: String) -> Color? {
    // lch(50% 40 30deg / 0.8)
    let original = lchString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("lch("), lowered.hasSuffix(")") else { return nil }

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
      if let p = ColorUtils.parsePercent(t) { return p * 100.0 }
      return Double(t)
    }
    func parseC(_ t: String) -> Double? {
      let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
      if let p = ColorUtils.parsePercent(s) { return p * 100.0 }
      return Double(s)
    }
    func parseH(_ t: String) -> Double? { ColorUtils.parseHslHue(t).map { $0 * 360.0 } }

    guard let L = parseL(tokens[0]), let C = parseC(tokens[1]), let Hdeg = parseH(tokens[2]) else {
      return nil
    }
    let alpha = alphaPart.flatMap { ColorUtils.parseAlphaUnit($0) } ?? 1.0

    let hueRadians = Hdeg * Double.pi / 180.0
    let aComponent = C * cos(hueRadians)
    let bComponent = C * sin(hueRadians)
    let rgb = ColorUtils.labToSRGB(lightness: L, aComponent: aComponent, bComponent: bComponent)
    return Color(
      red: clampUnit(rgb.red), green: clampUnit(rgb.green), blue: clampUnit(rgb.blue),
      opacity: clampUnit(alpha))
  }
}
