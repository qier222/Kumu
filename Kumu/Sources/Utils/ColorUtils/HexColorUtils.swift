import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func hexStringToColor(_ hexString: String) -> Color? {
    let trimmed = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.hasPrefix("#") else { return nil }
    var hex = trimmed
    hex.removeFirst()

    if hex.count == 3 || hex.count == 4 {
      hex = hex.map { "\($0)\($0)" }.joined()
    }

    guard hex.count == 6 || hex.count == 8 else { return nil }

    let scanner = Scanner(string: hex)
    var hexNumber: UInt64 = 0
    guard scanner.scanHexInt64(&hexNumber) else { return nil }

    let redComponent: Double
    let greenComponent: Double
    let blueComponent: Double
    let alphaComponent: Double

    if hex.count == 8 {
      // Expect RRGGBBAA
      redComponent = Double((hexNumber & 0xFF00_0000) >> 24) / 255.0
      greenComponent = Double((hexNumber & 0x00FF_0000) >> 16) / 255.0
      blueComponent = Double((hexNumber & 0x0000_FF00) >> 8) / 255.0
      alphaComponent = Double(hexNumber & 0x0000_00FF) / 255.0
    } else {
      // 6-digit: RRGGBB
      redComponent = Double((hexNumber & 0x00FF_0000) >> 16) / 255.0
      greenComponent = Double((hexNumber & 0x0000_FF00) >> 8) / 255.0
      blueComponent = Double(hexNumber & 0x0000_00FF) / 255.0
      alphaComponent = 1.0
    }

    return Color(
      red: redComponent, green: greenComponent, blue: blueComponent, opacity: alphaComponent)
  }
}
