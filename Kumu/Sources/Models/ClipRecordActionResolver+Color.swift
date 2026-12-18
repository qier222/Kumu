import AppKit
import SwiftUI

extension ClipRecordActionResolver {
  static func colorActions(for record: ClipRecord) -> [ClipRecordAction] {
    guard
      let source = record.color ?? record.text,
      let color = ColorUtils.stringToColor(source)
    else {
      return []
    }

    let nsColor = NSColor(color)
    let conversions:
      [(id: String, title: String, keywords: [String], output: String?, colorFormat: ColorFormat)] =
        [
          (
            id: "color.hex",
            title: "Convert to HEX",
            keywords: ["hex", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .hex),
            colorFormat: .hex
          ),
          (
            id: "color.rgb",
            title: "Convert to RGB",
            keywords: ["rgb", "rgba", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .rgb),
            colorFormat: .rgb
          ),
          (
            id: "color.rgba",
            title: "Convert to RGBA",
            keywords: ["rgba", "rgb", "color", "css", "alpha"],
            output: ColorUtils.rgbaString(from: nsColor),
            colorFormat: .rgb
          ),
          (
            id: "color.hsl",
            title: "Convert to HSL",
            keywords: ["hsl", "hsla", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .hsl),
            colorFormat: .hsl
          ),
          (
            id: "color.hwb",
            title: "Convert to HWB",
            keywords: ["hwb", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .hwb),
            colorFormat: .hwb
          ),
          (
            id: "color.cmyk",
            title: "Convert to CMYK",
            keywords: ["cmyk", "print", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .cmyk),
            colorFormat: .cmyk
          ),
          (
            id: "color.lab",
            title: "Convert to Lab",
            keywords: ["lab", "cie", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .lab),
            colorFormat: .lab
          ),
          (
            id: "color.lch",
            title: "Convert to LCH",
            keywords: ["lch", "cie", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .lch),
            colorFormat: .lch
          ),
          (
            id: "color.oklab",
            title: "Convert to OKLab",
            keywords: ["oklab", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .oklab),
            colorFormat: .oklab
          ),
          (
            id: "color.oklch",
            title: "Convert to OKLCH",
            keywords: ["oklch", "css", "color"],
            output: ColorUtils.formatColorString(from: nsColor, format: .oklch),
            colorFormat: .oklch
          ),
        ]

    return conversions.compactMap { conversion in
      guard let output = conversion.output else {
        return nil
      }

      return ClipRecordAction(
        id: conversion.id,
        title: conversion.title,
        keywords: conversion.keywords,
        output: output,
        outputType: .color,
        colorFormat: conversion.colorFormat
      )
    }
  }
}
