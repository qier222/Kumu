import AppKit
import Logging
import SwiftUI

extension ColorUtils {

  static func hwbStringToColor(_ hwbString: String) -> Color? {
    // hwb(180 0% 0% / 0.3)
    let original = hwbString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("hwb("), lowered.hasSuffix(")") else { return nil }

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else { return nil }
    let inside = String(original[original.index(after: start)..<end])

    let parts = inside.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
    let base = parts.first.map(String.init) ?? ""
    let alphaPart = parts.count == 2 ? String(parts[1]) : nil

    let tokens = base.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map { String($0) }
    guard tokens.count >= 3 else { return nil }

    guard let hue = ColorUtils.parseHslHue(tokens[0]) else { return nil }
    guard let whiteness = ColorUtils.parseUnitPercentLike(tokens[1]) else { return nil }
    guard let blackness = ColorUtils.parseUnitPercentLike(tokens[2]) else { return nil }

    var whitenessClamped = clampUnit(whiteness)
    var blacknessClamped = clampUnit(blackness)
    if whitenessClamped + blacknessClamped > 1.0 {
      let sum = whitenessClamped + blacknessClamped
      whitenessClamped /= sum
      blacknessClamped /= sum
    }
    let alphaValue = alphaPart.flatMap { ColorUtils.parseAlphaUnit($0) } ?? 1.0

    // base rgb at hue with full saturation/value
    let hueNormalized = hue
    let sectorIndex = floor(hueNormalized * 6.0)
    let fractional = hueNormalized * 6.0 - sectorIndex
    let pComponent = 0.0
    let qComponent = 1.0 - fractional
    let tComponent = fractional
    let modIndex = Int(sectorIndex) % 6
    let (rPrimary, gPrimary, bPrimary): (Double, Double, Double)
    switch modIndex {
    case 0: (rPrimary, gPrimary, bPrimary) = (1.0, tComponent, pComponent)
    case 1: (rPrimary, gPrimary, bPrimary) = (qComponent, 1.0, pComponent)
    case 2: (rPrimary, gPrimary, bPrimary) = (pComponent, 1.0, tComponent)
    case 3: (rPrimary, gPrimary, bPrimary) = (pComponent, qComponent, 1.0)
    case 4: (rPrimary, gPrimary, bPrimary) = (tComponent, pComponent, 1.0)
    default: (rPrimary, gPrimary, bPrimary) = (1.0, pComponent, qComponent)
    }

    let factor = 1.0 - whitenessClamped - blacknessClamped
    let redComponent = rPrimary * factor + whitenessClamped
    let greenComponent = gPrimary * factor + whitenessClamped
    let blueComponent = bPrimary * factor + whitenessClamped

    return Color(
      red: clampUnit(redComponent),
      green: clampUnit(greenComponent),
      blue: clampUnit(blueComponent),
      opacity: clampUnit(alphaValue)
    )
  }
}
