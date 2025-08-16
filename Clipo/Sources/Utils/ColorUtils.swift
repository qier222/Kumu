import SwiftUI

struct ColorUtils {
  private static func clampUnit(_ value: Double) -> Double {
    return max(0.0, min(1.0, value))
  }

  private static func parseFraction(_ expression: String) -> Double? {
    let noSpaces = expression.replacingOccurrences(of: " ", with: "")
    guard let slashIndex = noSpaces.firstIndex(of: "/") else { return nil }
    let numeratorString = noSpaces[..<slashIndex]
    let denominatorString = noSpaces[noSpaces.index(after: slashIndex)...]
    guard let numerator = Double(numeratorString), let denominator = Double(denominatorString),
      denominator != 0
    else { return nil }
    return numerator / denominator
  }

  private static func parsePercent(_ expression: String) -> Double? {
    guard expression.hasSuffix("%") else { return nil }
    let numberString = expression.dropLast()
    guard let value = Double(numberString) else { return nil }
    return value / 100.0
  }

  private static func normalizeAppleNumber(_ raw: String, componentKey: String) -> Double? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    let compact = trimmed.replacingOccurrences(of: " ", with: "")

    if let percent = parsePercent(compact) { return percent }
    if let fraction = parseFraction(compact) { return fraction }
    guard let value = Double(compact) else { return nil }

    let keyLowercased = componentKey.lowercased()
    if ["red", "green", "blue", "white"].contains(keyLowercased) {
      if value > 1.0 { return min(value, 255.0) / 255.0 }
      return value
    }
    if ["saturation", "brightness"].contains(keyLowercased) {
      if value > 1.0 { return min(value / 100.0, 1.0) }
      return value
    }
    if keyLowercased == "alpha" {
      if value > 1.0 { return min(value / 100.0, 1.0) }
      return value
    }
    if keyLowercased == "hue" {
      if value > 1.0 { return (value.truncatingRemainder(dividingBy: 360.0)) / 360.0 }
      return value
    }
    return value
  }

  private static func parseHslHue(_ raw: String) -> Double? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let compact = trimmed.replacingOccurrences(of: " ", with: "")

    if compact.hasSuffix("deg") {
      let number = compact.replacingOccurrences(of: "deg", with: "")
      guard let degrees = Double(number) else { return nil }
      let normalized = (degrees.truncatingRemainder(dividingBy: 360.0) + 360.0)
        .truncatingRemainder(dividingBy: 360.0)
      return normalized / 360.0
    }
    if compact.hasSuffix("turn") {
      let number = compact.replacingOccurrences(of: "turn", with: "")
      guard let turns = Double(number) else { return nil }
      return turns - floor(turns)
    }
    if compact.hasSuffix("rad") {
      let number = compact.replacingOccurrences(of: "rad", with: "")
      guard let radians = Double(number) else { return nil }
      let degrees = radians * 180.0 / Double.pi
      let normalized = (degrees.truncatingRemainder(dividingBy: 360.0) + 360.0)
        .truncatingRemainder(dividingBy: 360.0)
      return normalized / 360.0
    }
    if compact.hasSuffix("grad") {
      let number = compact.replacingOccurrences(of: "grad", with: "")
      guard let grad = Double(number) else { return nil }
      let degrees = grad * 0.9
      let normalized = (degrees.truncatingRemainder(dividingBy: 360.0) + 360.0)
        .truncatingRemainder(dividingBy: 360.0)
      return normalized / 360.0
    }
    guard let degrees = Double(compact) else { return nil }
    let normalized = (degrees.truncatingRemainder(dividingBy: 360.0) + 360.0)
      .truncatingRemainder(dividingBy: 360.0)
    return normalized / 360.0
  }

  private static func parseUnitPercentLike(_ raw: String) -> Double? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if let percent = parsePercent(trimmed) { return percent }
    guard let value = Double(trimmed) else { return nil }
    if value > 1.0 { return min(value / 100.0, 1.0) }
    return value
  }

  private static func parseAlphaUnit(_ raw: String) -> Double? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if let percent = parsePercent(trimmed) { return percent }
    guard let value = Double(trimmed) else { return nil }
    if value > 1.0 { return min(value / 100.0, 1.0) }
    return value
  }

  private static func hueToRgbComponent(pComponent: Double, qComponent: Double, temp: Double)
    -> Double
  {
    var tempValue = temp
    if tempValue < 0 { tempValue += 1 }
    if tempValue > 1 { tempValue -= 1 }
    if tempValue < 1.0 / 6.0 { return pComponent + (qComponent - pComponent) * 6.0 * tempValue }
    if tempValue < 1.0 / 2.0 { return qComponent }
    if tempValue < 2.0 / 3.0 {
      return pComponent + (qComponent - pComponent) * (2.0 / 3.0 - tempValue) * 6.0
    }
    return pComponent
  }

  static func stringToColor(_ colorString: String) -> Color? {
    let hexColor = hexStringToColor(colorString)
    if hexColor != nil {
      return hexColor
    }

    let rgbColor = rgbToColor(colorString)
    if rgbColor != nil {
      return rgbColor
    }

    let uiColor = appleColorStringToColor(colorString)
    if uiColor != nil {
      return uiColor
    }

    let hslColor = hslStringToColor(colorString)
    if hslColor != nil {
      return hslColor
    }

    return nil
  }

  static func hexStringToColor(_ hexString: String) -> Color? {
    var hex = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
    if hex.hasPrefix("#") { hex.removeFirst() }

    if hex.count == 3 || hex.count == 4 {
      hex = hex.map { "\($0)\($0)" }.joined()
    }

    guard hex.count == 6 || hex.count == 8 else { return nil }

    let scanner = Scanner(string: hex)
    var hexNumber: UInt64 = 0
    guard scanner.scanHexInt64(&hexNumber) else { return nil }

    let redComponent = Double((hexNumber & 0xFF00_0000) >> 24) / 255
    let greenComponent = Double((hexNumber & 0x00FF_0000) >> 16) / 255
    let blueComponent = Double((hexNumber & 0x0000_FF00) >> 8) / 255
    let alphaComponent = hex.count == 8 ? Double(hexNumber & 0x0000_00FF) / 255 : 1.0

    return Color(
      red: redComponent, green: greenComponent, blue: blueComponent, opacity: alphaComponent)
  }

  static func rgbToColor(_ rgbString: String) -> Color? {
    // rgba(255, 0, 0, 0.5)
    // rgb(255 0 0 / 0.5)
    // rgb(100% 50% 25%)
    // rgba(100% 50% 25% / 50%)

    let str = rgbString.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard str.hasPrefix("rgb") && str.hasSuffix(")") else { return nil }

    let startIndex = str.firstIndex(of: "(")!
    let endIndex = str.lastIndex(of: ")")!
    let valuesString = str[str.index(after: startIndex)..<endIndex]
    let components = valuesString.split(separator: ",").map {
      $0.trimmingCharacters(in: .whitespaces)
    }

    guard components.count == 3 || components.count == 4 else { return nil }

    func parseComponent(_ str: String, isAlpha: Bool = false) -> Double? {
      if str.hasSuffix("%") && !isAlpha {
        let numStr = str.dropLast()
        guard let val = Double(numStr) else { return nil }
        return val / 100
      } else {
        guard let val = Double(str) else { return nil }
        return isAlpha ? val : val / 255
      }
    }

    guard let redComponent = parseComponent(components[0]),
      let greenComponent = parseComponent(components[1]),
      let blueComponent = parseComponent(components[2])
    else { return nil }

    let alphaComponent: Double
    if components.count == 4 {
      guard let alpha = parseComponent(components[3], isAlpha: true) else { return nil }
      alphaComponent = alpha
    } else {
      alphaComponent = 1.0
    }

    return Color(
      red: redComponent, green: greenComponent, blue: blueComponent, opacity: alphaComponent)
  }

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

struct RGBA {
  let red: CGFloat
  let green: CGFloat
  let blue: CGFloat
  let alpha: CGFloat
}

extension Color {
  func toRGBA() -> RGBA? {
    #if os(iOS)
      let uiColor = UIColor(self)
    #elseif os(macOS)
      let uiColor = NSColor(self)
    #endif

    var red: CGFloat = uiColor.redComponent
    var green: CGFloat = uiColor.greenComponent
    var blue: CGFloat = uiColor.blueComponent
    var alpha: CGFloat = uiColor.alphaComponent

    return RGBA(red: red, green: green, blue: blue, alpha: alpha)
  }

  func toRGBAString() -> String {
    let rgba = toRGBA()
    guard let rgba = rgba else {
      return ""
    }

    let red = Int(rgba.red * 255)
    let green = Int(rgba.green * 255)
    let blue = Int(rgba.blue * 255)
    let alpha = Int(rgba.alpha * 255)
    return "rgba(\(red), \(green), \(blue), \(alpha))"
  }
}
