import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func hslStringToColor(_ hslString: String) -> Color? {
    // hsl(180, 50%, 50%)
    // hsla(180, 50%, 50%, 0.3)
    // hsl(180 50% 50% / 30%)
    let original = hslString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()

    guard lowered.hasPrefix("hsl(") || lowered.hasPrefix("hsla(") else { return nil }
    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else {
      return nil
    }

    let inside = original[original.index(after: start)..<end]

    func parseHue(_ raw: String) -> Double? { ColorUtils.parseHslHue(raw) }

    func parsePercentish(_ raw: String) -> Double? { ColorUtils.parseUnitPercentLike(raw) }

    func parseAlpha(_ raw: String) -> Double? { ColorUtils.parseAlphaUnit(raw) }

    let slashSeparated = inside.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)
    let valuesPart = slashSeparated.first.map(String.init) ?? String(inside)
    let alphaPart = slashSeparated.count == 2 ? String(slashSeparated[1]) : nil

    let baseComponents: [String]
    if valuesPart.contains(",") {
      baseComponents = valuesPart.split(separator: ",").map {
        String($0).trimmingCharacters(in: .whitespacesAndNewlines)
      }
    } else {
      baseComponents = valuesPart.split(whereSeparator: { $0.isWhitespace }).map { String($0) }
    }

    guard baseComponents.count >= 3 else { return nil }

    guard let hue = parseHue(baseComponents[0]),
      let saturation = parsePercentish(baseComponents[1]),
      let lightness = parsePercentish(baseComponents[2])
    else { return nil }

    var alpha: Double = 1.0
    if let alphaPart = alphaPart, !alphaPart.isEmpty {
      alpha = parseAlpha(alphaPart) ?? 1.0
    } else if baseComponents.count >= 4 {
      alpha = parseAlpha(baseComponents[3]) ?? 1.0
    }

    func clamp01(_ value: Double) -> Double { ColorUtils.clampUnit(value) }

    func hue2rgb(_ pComponent: Double, _ qComponent: Double, _ tempValue: Double) -> Double {
      return ColorUtils.hueToRgbComponent(
        pComponent: pComponent, qComponent: qComponent, temp: tempValue)
    }

    let redOut: Double
    let greenOut: Double
    let blueOut: Double

    if saturation == 0 {
      redOut = lightness
      greenOut = lightness
      blueOut = lightness
    } else {
      let qVal =
        lightness < 0.5
        ? (lightness * (1 + saturation))
        : (lightness + saturation - lightness * saturation)
      let pVal = 2 * lightness - qVal
      redOut = hue2rgb(pVal, qVal, hue + 1.0 / 3.0)
      greenOut = hue2rgb(pVal, qVal, hue)
      blueOut = hue2rgb(pVal, qVal, hue - 1.0 / 3.0)
    }

    return Color(
      red: clamp01(redOut), green: clamp01(greenOut), blue: clamp01(blueOut),
      opacity: clamp01(alpha))
  }
}
