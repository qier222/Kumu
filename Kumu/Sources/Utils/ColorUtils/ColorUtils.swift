import AppKit
import Logging
import SwiftUI

struct ColorUtils {
  private static let logger = Logger(label: Constants.loggerLabel("color-utils"))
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

    let uiColor = appleColorStringToColor(colorString)
    if uiColor != nil {
      logger.info("🎨 colorString is apple: \(colorString)")
      return uiColor
    }

    let hslColor = hslStringToColor(colorString)
    if hslColor != nil {
      logger.info("🎨 colorString is hsl: \(colorString)")
      return hslColor
    }

    let hwbColor = hwbStringToColor(colorString)
    if hwbColor != nil {
      logger.info("🎨 colorString is hwb: \(colorString)")
      return hwbColor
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

  static func formatColorString(from color: NSColor, format: ColorFormat) -> String? {
    guard let components = srgbComponents(from: color) else {
      return nil
    }

    switch format {
    case .hex:
      return formatHex(components)
    case .rgb:
      return formatRGB(components)
    case .hsl:
      return formatHSL(components)
    case .hwb:
      return formatHWB(components)
    case .cmyk:
      return formatCMYK(components)
    case .lab:
      return formatLab(components)
    case .lch:
      return formatLCH(components)
    case .oklab:
      return formatOKLab(components)
    case .oklch:
      return formatOKLCH(components)
    }
  }

  static func rgbaString(from color: NSColor) -> String? {
    guard let components = srgbComponents(from: color) else {
      return nil
    }

    let red = byteValue(for: components.red)
    let green = byteValue(for: components.green)
    let blue = byteValue(for: components.blue)
    let alpha = formattedNumber(components.alpha, fractionDigits: 3)
    return "rgba(\(red), \(green), \(blue), \(alpha))"
  }

  // MARK: - Color space conversion helpers

  static func gammaDecodeSRGB(_ component: Double) -> Double {
    let clamped = clampUnit(component)
    if clamped <= 0.04045 { return clamped / 12.92 }
    return pow((clamped + 0.055) / 1.055, 2.4)
  }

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

  static func xyzD65ToD50(_ xD65: Double, _ yD65: Double, _ zD65: Double)
    -> (x: Double, y: Double, z: Double)
  {
    let x =
      1.0479298208405488 * xD65 + 0.022946793341019088 * yD65
      - 0.05019222954313557 * zD65
    let y =
      0.029627815688159344 * xD65 + 0.990434484573249 * yD65
      - 0.01707382502938514 * zD65
    let z =
      -0.009243058152591178 * xD65 + 0.015055144896577895 * yD65
      + 0.7518742899580008 * zD65
    return (x, y, z)
  }

  static func srgbToXYZD65(_ red: Double, _ green: Double, _ blue: Double)
    -> (x: Double, y: Double, z: Double)
  {
    let rLinear = gammaDecodeSRGB(red)
    let gLinear = gammaDecodeSRGB(green)
    let bLinear = gammaDecodeSRGB(blue)

    let x = 0.4124564 * rLinear + 0.3575761 * gLinear + 0.1804375 * bLinear
    let y = 0.2126729 * rLinear + 0.7151522 * gLinear + 0.0721750 * bLinear
    let z = 0.0193339 * rLinear + 0.1191920 * gLinear + 0.9503041 * bLinear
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
    if trimmed.hasPrefix("hwb(") && trimmed.hasSuffix(")") {
      return "HWB"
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

  private static func srgbComponents(from color: NSColor) -> (
    red: Double, green: Double, blue: Double, alpha: Double
  )? {
    guard let sRGBColor = color.usingColorSpace(.sRGB) else {
      return nil
    }

    return (
      red: Double(sRGBColor.redComponent),
      green: Double(sRGBColor.greenComponent),
      blue: Double(sRGBColor.blueComponent),
      alpha: Double(sRGBColor.alphaComponent)
    )
  }

  private static func formatHex(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let red = byteValue(for: components.red)
    let green = byteValue(for: components.green)
    let blue = byteValue(for: components.blue)
    let alpha = byteValue(for: components.alpha)

    if isOpaque(components.alpha) {
      return String(format: "#%02X%02X%02X", red, green, blue)
    }

    return String(format: "#%02X%02X%02X%02X", red, green, blue, alpha)
  }

  private static func formatRGB(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let red = byteValue(for: components.red)
    let green = byteValue(for: components.green)
    let blue = byteValue(for: components.blue)

    if isOpaque(components.alpha) {
      return "rgb(\(red), \(green), \(blue))"
    }

    return
      "rgba(\(red), \(green), \(blue), \(formattedNumber(components.alpha, fractionDigits: 3)))"
  }

  private static func formatHSL(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let hsl = hslComponents(from: components)
    let base =
      "hsl(\(formattedNumber(hsl.hue, fractionDigits: 2)) \(percentString(hsl.saturation)) \(percentString(hsl.lightness))"

    if isOpaque(components.alpha) {
      return "\(base))"
    }

    return "\(base) / \(percentString(components.alpha)))"
  }

  private static func formatHWB(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let hsl = hslComponents(from: components)
    let whiteness = min(components.red, components.green, components.blue)
    let blackness = 1.0 - max(components.red, components.green, components.blue)
    let base =
      "hwb(\(formattedNumber(hsl.hue, fractionDigits: 2)) \(percentString(whiteness)) \(percentString(blackness))"

    if isOpaque(components.alpha) {
      return "\(base))"
    }

    return "\(base) / \(percentString(components.alpha)))"
  }

  private static func formatCMYK(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let cmyk = cmykComponents(from: components)
    let base =
      "cmyk(\(percentString(cmyk.cyan)) \(percentString(cmyk.magenta)) \(percentString(cmyk.yellow)) \(percentString(cmyk.keyBlack))"

    if isOpaque(components.alpha) {
      return "\(base))"
    }

    return "\(base) / \(percentString(components.alpha)))"
  }

  private static func formatLab(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let lab = labComponents(from: components)
    let base =
      "lab(\(percentString(lab.lightness / 100.0)) \(formattedNumber(lab.aComponent, fractionDigits: 2)) \(formattedNumber(lab.bComponent, fractionDigits: 2))"

    if isOpaque(components.alpha) {
      return "\(base))"
    }

    return "\(base) / \(percentString(components.alpha)))"
  }

  private static func formatLCH(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let lch = lchComponents(from: components)
    let base =
      "lch(\(percentString(lch.lightness / 100.0)) \(formattedNumber(lch.chroma, fractionDigits: 2)) \(formattedNumber(lch.hue, fractionDigits: 2))"

    if isOpaque(components.alpha) {
      return "\(base))"
    }

    return "\(base) / \(percentString(components.alpha)))"
  }

  private static func formatOKLab(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let oklab = oklabComponents(from: components)
    let base =
      "oklab(\(percentString(oklab.lightness)) \(formattedNumber(oklab.aComponent, fractionDigits: 4)) \(formattedNumber(oklab.bComponent, fractionDigits: 4))"

    if isOpaque(components.alpha) {
      return "\(base))"
    }

    return "\(base) / \(percentString(components.alpha)))"
  }

  private static func formatOKLCH(
    _ components: (red: Double, green: Double, blue: Double, alpha: Double)
  )
    -> String
  {
    let oklch = oklchComponents(from: components)
    let base =
      "oklch(\(percentString(oklch.lightness)) \(formattedNumber(oklch.chroma, fractionDigits: 4)) \(formattedNumber(oklch.hue, fractionDigits: 2))"

    if isOpaque(components.alpha) {
      return "\(base))"
    }

    return "\(base) / \(percentString(components.alpha)))"
  }

  private static func hslComponents(
    from components: (red: Double, green: Double, blue: Double, alpha: Double)
  ) -> (hue: Double, saturation: Double, lightness: Double) {
    let maxValue = max(components.red, components.green, components.blue)
    let minValue = min(components.red, components.green, components.blue)
    let delta = maxValue - minValue
    let lightness = (maxValue + minValue) / 2.0

    guard delta > 0 else {
      return (hue: 0, saturation: 0, lightness: lightness)
    }

    let saturation = delta / (1.0 - abs(2.0 * lightness - 1.0))
    let hue: Double
    if maxValue == components.red {
      hue =
        60.0
        * (((components.green - components.blue) / delta).truncatingRemainder(dividingBy: 6.0))
    } else if maxValue == components.green {
      hue = 60.0 * (((components.blue - components.red) / delta) + 2.0)
    } else {
      hue = 60.0 * (((components.red - components.green) / delta) + 4.0)
    }

    return (
      hue: normalizedDegrees(hue),
      saturation: clampUnit(saturation),
      lightness: clampUnit(lightness)
    )
  }

  private static func cmykComponents(
    from components: (red: Double, green: Double, blue: Double, alpha: Double)
  ) -> (cyan: Double, magenta: Double, yellow: Double, keyBlack: Double) {
    let keyBlack = 1.0 - max(components.red, components.green, components.blue)
    guard keyBlack < 1.0 else {
      return (cyan: 0, magenta: 0, yellow: 0, keyBlack: 1)
    }

    let cyan = (1.0 - components.red - keyBlack) / (1.0 - keyBlack)
    let magenta = (1.0 - components.green - keyBlack) / (1.0 - keyBlack)
    let yellow = (1.0 - components.blue - keyBlack) / (1.0 - keyBlack)
    return (
      cyan: clampUnit(cyan),
      magenta: clampUnit(magenta),
      yellow: clampUnit(yellow),
      keyBlack: clampUnit(keyBlack)
    )
  }

  private static func labComponents(
    from components: (red: Double, green: Double, blue: Double, alpha: Double)
  ) -> (lightness: Double, aComponent: Double, bComponent: Double) {
    let xyzD65 = srgbToXYZD65(components.red, components.green, components.blue)
    let xyzD50 = xyzD65ToD50(xyzD65.x, xyzD65.y, xyzD65.z)

    let xRatio = xyzD50.x / 0.96422
    let yRatio = xyzD50.y / 1.0
    let zRatio = xyzD50.z / 0.82521
    let epsilon = 216.0 / 24389.0
    let kappa = 24389.0 / 27.0

    func f(_ value: Double) -> Double {
      if value > epsilon {
        return pow(value, 1.0 / 3.0)
      }
      return (kappa * value + 16.0) / 116.0
    }

    let fX = f(xRatio)
    let fY = f(yRatio)
    let fZ = f(zRatio)
    return (
      lightness: max(0, 116.0 * fY - 16.0),
      aComponent: 500.0 * (fX - fY),
      bComponent: 200.0 * (fY - fZ)
    )
  }

  private static func lchComponents(
    from components: (red: Double, green: Double, blue: Double, alpha: Double)
  ) -> (lightness: Double, chroma: Double, hue: Double) {
    let lab = labComponents(from: components)
    let chroma = sqrt((lab.aComponent * lab.aComponent) + (lab.bComponent * lab.bComponent))
    let hue = normalizedDegrees(atan2(lab.bComponent, lab.aComponent) * 180.0 / Double.pi)
    return (lightness: lab.lightness, chroma: chroma, hue: hue)
  }

  private static func oklabComponents(
    from components: (red: Double, green: Double, blue: Double, alpha: Double)
  ) -> (lightness: Double, aComponent: Double, bComponent: Double) {
    let rLinear = gammaDecodeSRGB(components.red)
    let gLinear = gammaDecodeSRGB(components.green)
    let bLinear = gammaDecodeSRGB(components.blue)

    let lIntermediate = 0.4122214708 * rLinear + 0.5363325363 * gLinear + 0.0514459929 * bLinear
    let mIntermediate = 0.2119034982 * rLinear + 0.6806995451 * gLinear + 0.1073969566 * bLinear
    let sIntermediate = 0.0883024619 * rLinear + 0.2817188376 * gLinear + 0.6299787005 * bLinear

    let lRoot = pow(max(lIntermediate, 0), 1.0 / 3.0)
    let mRoot = pow(max(mIntermediate, 0), 1.0 / 3.0)
    let sRoot = pow(max(sIntermediate, 0), 1.0 / 3.0)

    return (
      lightness: 0.2104542553 * lRoot + 0.7936177850 * mRoot - 0.0040720468 * sRoot,
      aComponent: 1.9779984951 * lRoot - 2.4285922050 * mRoot + 0.4505937099 * sRoot,
      bComponent: 0.0259040371 * lRoot + 0.7827717662 * mRoot - 0.8086757660 * sRoot
    )
  }

  private static func oklchComponents(
    from components: (red: Double, green: Double, blue: Double, alpha: Double)
  ) -> (lightness: Double, chroma: Double, hue: Double) {
    let oklab = oklabComponents(from: components)
    let chroma = sqrt((oklab.aComponent * oklab.aComponent) + (oklab.bComponent * oklab.bComponent))
    let hue = normalizedDegrees(atan2(oklab.bComponent, oklab.aComponent) * 180.0 / Double.pi)
    return (lightness: oklab.lightness, chroma: chroma, hue: hue)
  }

  private static func byteValue(for component: Double) -> Int {
    Int((clampUnit(component) * 255.0).rounded())
  }

  private static func percentString(_ value: Double, fractionDigits: Int = 2) -> String {
    "\(formattedNumber(value * 100.0, fractionDigits: fractionDigits))%"
  }

  private static func formattedNumber(_ value: Double, fractionDigits: Int) -> String {
    let sanitized = abs(value) < 0.000_000_1 ? 0 : value
    var text = String(format: "%.\(fractionDigits)f", sanitized)
    while text.contains("."), text.last == "0" {
      text.removeLast()
    }
    if text.last == "." {
      text.removeLast()
    }
    return text
  }

  private static func normalizedDegrees(_ degrees: Double) -> Double {
    let normalized = (degrees.truncatingRemainder(dividingBy: 360.0) + 360.0)
      .truncatingRemainder(dividingBy: 360.0)
    if abs(normalized - 360.0) < 0.000_1 {
      return 0
    }
    return normalized
  }

  private static func isOpaque(_ alpha: Double) -> Bool {
    abs(alpha - 1.0) < 0.000_1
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
    let alpha = rgbColor.alphaComponent

    return "rgba(\(Int(red)), \(Int(green)), \(Int(blue)), \(alpha))"
  }
}

extension String {
  func toColor() -> Color? {
    return ColorUtils.stringToColor(self)
  }
}
