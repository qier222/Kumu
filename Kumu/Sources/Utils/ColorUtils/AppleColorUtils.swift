import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func appleColorStringToColor(_ appleColorString: String) -> Color? {
    // UIColor(red: 0.5, green: 0.2, blue: 0.8, alpha: 1.0)
    // UIColor(red: 128/255, green: 51/255, blue: 204/255, alpha: 1.0)
    // UIColor(white: 0.7, alpha: 1.0)
    // UIColor(hue: 0.8, saturation: 0.5, brightness: 0.7, alpha: 1.0)
    // 以及上面的 UIColor 换成 Color/NSColor 的格式
    let original = appleColorString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()

    guard lowered.contains("uicolor(") || lowered.contains("nscolor(") || lowered.contains("color(")
    else {
      return nil
    }

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else {
      return nil
    }

    let inside = original[original.index(after: start)..<end]

    func normalizeNumber(_ raw: String, forKey key: String) -> Double? {
      return ColorUtils.normalizeAppleNumber(raw, componentKey: key)
    }

    // Split top-level arguments by comma
    let parts = inside.split(separator: ",").map {
      $0.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var labeled: [String: String] = [:]
    var positional: [String] = []

    for part in parts {
      if let colon = part.firstIndex(of: ":") {
        let key = part[..<colon].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let value = part[part.index(after: colon)...].trimmingCharacters(
          in: .whitespacesAndNewlines)
        labeled[key] = value
      } else if !part.isEmpty {
        positional.append(part)
      }
    }

    func clamp01(_ value: Double) -> Double { ColorUtils.clampUnit(value) }

    if let whiteStr = labeled["white"], let white = normalizeNumber(whiteStr, forKey: "white") {
      let alphaLabel = labeled["alpha"] ?? labeled["opacity"]
      let alpha = alphaLabel.flatMap { normalizeNumber($0, forKey: "alpha") } ?? 1.0
      return Color(
        red: clamp01(white), green: clamp01(white), blue: clamp01(white), opacity: clamp01(alpha))
    }

    if let hueStr = labeled["hue"],
      let satStr = labeled["saturation"],
      let briStr = labeled["brightness"],
      let hue = normalizeNumber(hueStr, forKey: "hue"),
      let saturation = normalizeNumber(satStr, forKey: "saturation"),
      let brightness = normalizeNumber(briStr, forKey: "brightness")
    {
      let alphaLabel = labeled["alpha"] ?? labeled["opacity"]
      let alpha = alphaLabel.flatMap { normalizeNumber($0, forKey: "alpha") } ?? 1.0
      return Color(
        hue: clamp01(hue), saturation: clamp01(saturation), brightness: clamp01(brightness),
        opacity: clamp01(alpha))
    }

    if let rStr = labeled["red"], let gStr = labeled["green"], let bStr = labeled["blue"],
      let redValue = normalizeNumber(rStr, forKey: "red"),
      let greenValue = normalizeNumber(gStr, forKey: "green"),
      let blueValue = normalizeNumber(bStr, forKey: "blue")
    {
      let alphaLabel = labeled["alpha"] ?? labeled["opacity"]
      let alpha = alphaLabel.flatMap { normalizeNumber($0, forKey: "alpha") } ?? 1.0
      return Color(
        red: clamp01(redValue), green: clamp01(greenValue), blue: clamp01(blueValue),
        opacity: clamp01(alpha))
    }

    // Fallback: positional parameters (red, green, blue, [alpha])
    if positional.count == 3 || positional.count == 4 {
      guard let redVal = normalizeNumber(positional[0], forKey: "red"),
        let greenVal = normalizeNumber(positional[1], forKey: "green"),
        let blueVal = normalizeNumber(positional[2], forKey: "blue")
      else { return nil }
      let alpha =
        positional.count == 4 ? (normalizeNumber(positional[3], forKey: "alpha") ?? 1.0) : 1.0
      return Color(
        red: clamp01(redVal), green: clamp01(greenVal), blue: clamp01(blueVal),
        opacity: clamp01(alpha))
    }

    return nil
  }
}
