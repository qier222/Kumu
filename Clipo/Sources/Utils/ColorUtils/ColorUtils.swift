import AppKit
import Logging
import SwiftUI

struct ColorUtils {
  private static let logger = Logger(label: "com.getclipo.color-utils")
  static func stringToColor(_ colorString: String) -> Color? {
    let hexColor = hexStringToColor(colorString)
    if hexColor != nil {
      logger.info("🎨 colorString is hex: \(colorString)")
      return hexColor
    }

    let rgbColor = rgbStringToColor(colorString)
    if rgbColor != nil {
      logger.info("🎨 colorString is rgb: \(colorString)")
      return rgbColor
    }

    // let uiColor = appleColorStringToColor(colorString)
    // if uiColor != nil {
    //   logger.info("🎨 colorString is apple: \(colorString)")
    //   return uiColor
    // }

    let hslColor = hslStringToColor(colorString)
    if hslColor != nil {
      logger.info("🎨 colorString is hsl: \(colorString)")
      return hslColor
    }

    let lchColor = lchStringToColor(colorString)
    if lchColor != nil {
      logger.info("🎨 colorString is lch: \(colorString)")
      return lchColor
    }

    let labColor = labStringToColor(colorString)
    if labColor != nil {
      logger.info("🎨 colorString is lab: \(colorString)")
      return labColor
    }

    let oklabColor = oklabStringToColor(colorString)
    if oklabColor != nil {
      logger.info("🎨 colorString is oklab: \(colorString)")
      return oklabColor
    }

    let oklchColor = oklchStringToColor(colorString)
    if oklchColor != nil {
      logger.info("🎨 colorString is oklch: \(colorString)")
      return oklchColor
    }

    let cmykColor = cmykStringToColor(colorString)
    if cmykColor != nil {
      logger.info("🎨 colorString is cmyk: \(colorString)")
      return cmykColor
    }

    return nil
  }

  static func clampUnit(_ value: Double) -> Double {
    return max(0.0, min(1.0, value))
  }

  // MARK: - Color space conversion helpers

  static func gammaEncodeSRGB(_ linearComponent: Double) -> Double {
    if linearComponent <= 0.0 { return 0.0 }
    if linearComponent >= 1.0 { return 1.0 }
    if linearComponent <= 0.0031308 { return 12.92 * linearComponent }
    return 1.055 * pow(linearComponent, 1.0 / 2.4) - 0.055
  }

  static func xyzD65ToSRGB(_ xComponent: Double, _ yComponent: Double, _ zComponent: Double)
    -> (red: Double, green: Double, blue: Double)
  {
    // Linear sRGB from XYZ (D65)
    let rLinear = 3.2406 * xComponent - 1.5372 * yComponent - 0.4986 * zComponent
    let gLinear = -0.9689 * xComponent + 1.8758 * yComponent + 0.0415 * zComponent
    let bLinear = 0.0557 * xComponent - 0.2040 * yComponent + 1.0570 * zComponent
    return (
      red: gammaEncodeSRGB(rLinear),
      green: gammaEncodeSRGB(gLinear),
      blue: gammaEncodeSRGB(bLinear)
    )
  }

  static func xyzD50ToD65(_ xD50: Double, _ yD50: Double, _ zD50: Double)
    -> (x: Double, y: Double, z: Double)
  {
    // Bradford adaptation matrix (D50 -> D65)
    // Values from well-known implementations
    let x = 0.9554734527042182 * xD50 - 0.023098536874261423 * yD50 + 0.0632593086610217 * zD50
    let y = -0.028369706963208136 * xD50 + 1.0099954580058226 * yD50 + 0.021041398966943008 * zD50
    let z = 0.012314001688319899 * xD50 - 0.020507696433477912 * yD50 + 1.3303659366080753 * zD50
    return (x, y, z)
  }

  static func labToSRGB(lightness: Double, aComponent: Double, bComponent: Double)
    -> (red: Double, green: Double, blue: Double)
  {
    // Convert Lab(D50) -> XYZ(D50)
    let fY = (lightness + 16.0) / 116.0
    let fX = fY + (aComponent / 500.0)
    let fZ = fY - (bComponent / 200.0)

    let delta = 6.0 / 29.0
    func fInv(_ value: Double) -> Double {
      let valueCubed = value * value * value
      if valueCubed > (delta * delta * delta) {
        return valueCubed
      }
      return (value - 16.0 / 116.0) / 7.787037037  // 7.787 = 24389/27 / 116
    }

    let xRatio = fInv(fX)
    let yRatio = fInv(fY)
    let zRatio = fInv(fZ)

    // D50 reference white
    let x50 = 0.96422 * xRatio
    let y50 = 1.00000 * yRatio
    let z50 = 0.82521 * zRatio

    // Adapt to D65
    let d65 = xyzD50ToD65(x50, y50, z50)

    // To sRGB
    return xyzD65ToSRGB(d65.x, d65.y, d65.z)
  }

  static func oklabToSRGB(lightness: Double, aComponent: Double, bComponent: Double)
    -> (red: Double, green: Double, blue: Double)
  {
    // From Björn Ottosson's Oklab reference implementation
    let lIntermediate = lightness + 0.3963377774 * aComponent + 0.2158037573 * bComponent
    let mIntermediate = lightness - 0.1055613458 * aComponent - 0.0638541728 * bComponent
    let sIntermediate = lightness - 0.0894841775 * aComponent - 1.2914855480 * bComponent

    let lLinear = lIntermediate * lIntermediate * lIntermediate
    let mLinear = mIntermediate * mIntermediate * mIntermediate
    let sLinear = sIntermediate * sIntermediate * sIntermediate

    let rLinear = +4.0767416621 * lLinear - 3.3077115913 * mLinear + 0.2309699292 * sLinear
    let gLinear = -1.2684380046 * lLinear + 2.6097574011 * mLinear - 0.3413193965 * sLinear
    let bLinear = -0.0041960863 * lLinear - 0.7034186147 * mLinear + 1.7076147010 * sLinear

    return (
      red: gammaEncodeSRGB(rLinear),
      green: gammaEncodeSRGB(gLinear),
      blue: gammaEncodeSRGB(bLinear)
    )
  }

  static func parseFraction(_ expression: String) -> Double? {
    let noSpaces = expression.replacingOccurrences(of: " ", with: "")
    guard let slashIndex = noSpaces.firstIndex(of: "/") else { return nil }
    let numeratorString = noSpaces[..<slashIndex]
    let denominatorString = noSpaces[noSpaces.index(after: slashIndex)...]
    guard let numerator = Double(numeratorString), let denominator = Double(denominatorString),
      denominator != 0
    else { return nil }
    return numerator / denominator
  }

  static func parsePercent(_ expression: String) -> Double? {
    guard expression.hasSuffix("%") else { return nil }
    let numberString = expression.dropLast()
    guard let value = Double(numberString) else { return nil }
    return value / 100.0
  }

  static func normalizeAppleNumber(_ raw: String, componentKey: String) -> Double? {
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

  static func parseHslHue(_ raw: String) -> Double? {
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

  static func parseUnitPercentLike(_ raw: String) -> Double? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if let percent = parsePercent(trimmed) { return percent }
    guard let value = Double(trimmed) else { return nil }
    if value > 1.0 { return min(value / 100.0, 1.0) }
    return value
  }

  static func parseAlphaUnit(_ raw: String) -> Double? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if let percent = parsePercent(trimmed) { return percent }
    guard let value = Double(trimmed) else { return nil }
    if value > 1.0 { return min(value / 100.0, 1.0) }
    return value
  }

  static func hueToRgbComponent(pComponent: Double, qComponent: Double, temp: Double)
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

  static func getColorFormat(_ colorString: String) -> String? {
    let trimmed = colorString.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if trimmed.isEmpty { return nil }

    logger.info("🎨 colorString: \(colorString) trimmed: \(trimmed)")

    if trimmed.hasPrefix("#") {
      return "HEX"
    }
    if trimmed.hasPrefix("rgb(") && trimmed.hasSuffix(")") {
      return "RGB"
    }
    if trimmed.hasPrefix("rgba(") && trimmed.hasSuffix(")") {
      return "RGBA"
    }
    if trimmed.hasPrefix("hsl(") && trimmed.hasSuffix(")") {
      return "HSL"
    }
    if trimmed.hasPrefix("hsla(") && trimmed.hasSuffix(")") {
      return "HSLA"
    }
    if trimmed.hasPrefix("oklab(") && trimmed.hasSuffix(")") {
      return "OKLab"
    }
    if trimmed.hasPrefix("oklch(") && trimmed.hasSuffix(")") {
      return "OKLCH"
    }
    if trimmed.hasPrefix("lab(") && trimmed.hasSuffix(")") {
      return "Lab"
    }
    if trimmed.hasPrefix("lch(") && trimmed.hasSuffix(")") {
      return "LCH"
    }
    if trimmed.hasPrefix("cmyk(") && trimmed.hasSuffix(")") {
      return "CMYK"
    }
    if trimmed.hasPrefix("uicolor(") && trimmed.hasSuffix(")") {
      return "UIColor"
    }
    if trimmed.hasPrefix("nscolor(") && trimmed.hasSuffix(")") {
      return "NSColor"
    }
    return nil
  }
}

struct RGBA {
  let red: CGFloat
  let green: CGFloat
  let blue: CGFloat
  let alpha: CGFloat
}

extension Color {
  func toRGBAString() -> String {
    let nsColor = NSColor(self)
    guard let rgbColor = nsColor.usingColorSpace(.sRGB) else {
      return ""
    }

    let red = rgbColor.redComponent * 255
    let green = rgbColor.greenComponent * 255
    let blue = rgbColor.blueComponent * 255
    let alpha = rgbColor.alphaComponent * 255

    return "rgba(\(Int(red)), \(Int(green)), \(Int(blue)), \(Int(alpha)))"
  }
}

extension String {
  func toColor() -> Color? {
    return ColorUtils.stringToColor(self)
  }
}
