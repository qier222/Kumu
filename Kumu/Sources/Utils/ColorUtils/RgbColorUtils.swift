import AppKit
import Logging
import SwiftUI

extension ColorUtils {
  static func rgbStringToColor(_ rgbString: String) -> Color? {
    // 只支持格式: rgb(255 255 255) 或 rgba(255 255 255 1)
    // RGB 值范围: 0-255
    // Alpha 值范围: 0-1

    let original = rgbString.trimmingCharacters(in: .whitespacesAndNewlines)
    let lowered = original.lowercased()
    guard lowered.hasPrefix("rgb(") || lowered.hasPrefix("rgba("),
      lowered.hasSuffix(")")
    else { return nil }

    guard let start = original.firstIndex(of: "("), let end = original.lastIndex(of: ")"),
      start < end
    else {
      return nil
    }
    let inside = String(original[original.index(after: start)..<end])

    // 解析 RGB 组件 (0-255 范围)
    func parseRgbComponent(_ token: String) -> Double? {
      let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let numericValue = Double(trimmed) else { return nil }
      // 确保值在 0-255 范围内
      let clampedValue = max(0, min(255, numericValue))
      return clampedValue / 255.0
    }

    // 解析 Alpha 组件 (0-1 范围)
    func parseAlphaComponent(_ token: String) -> Double? {
      let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
      guard let numericValue = Double(trimmed) else { return nil }
      // 确保值在 0-1 范围内
      return max(0, min(1, numericValue))
    }

    // 支持空格分隔和逗号分隔的格式
    let tokens = inside.split(whereSeparator: { $0.isWhitespace || $0 == "," }).map { String($0) }

    if tokens.count == 3 {
      // rgb(255 255 255) 格式
      guard let redValue = parseRgbComponent(tokens[0]),
        let greenValue = parseRgbComponent(tokens[1]),
        let blueValue = parseRgbComponent(tokens[2])
      else { return nil }
      return Color(red: redValue, green: greenValue, blue: blueValue, opacity: 1.0)
    } else if tokens.count == 4 {
      // rgba(255 255 255 1) 格式
      guard let redValue = parseRgbComponent(tokens[0]),
        let greenValue = parseRgbComponent(tokens[1]),
        let blueValue = parseRgbComponent(tokens[2]),
        let alphaValue = parseAlphaComponent(tokens[3])
      else { return nil }
      return Color(red: redValue, green: greenValue, blue: blueValue, opacity: alphaValue)
    } else {
      return nil
    }
  }
}
