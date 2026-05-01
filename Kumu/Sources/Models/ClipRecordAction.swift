import AppKit
import SwiftUI

struct ClipRecordAction: Identifiable, Hashable {
  let id: String
  let title: String
  let keywords: [String]
  let output: String
  let colorFormat: ColorFormat

  func matches(_ query: String) -> Bool {
    matchScore(for: query) != nil
  }

  func matchScore(for query: String) -> Int? {
    let tokens =
      query
      .split(whereSeparator: \.isWhitespace)
      .map { String($0).lowercased() }

    guard !tokens.isEmpty else {
      return 0
    }

    var score = 0
    for token in tokens {
      guard let tokenScore = matchScore(forToken: token) else {
        return nil
      }
      score += tokenScore
    }

    return score
  }

  private func matchScore(forToken token: String) -> Int? {
    let titleWords =
      title
      .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
      .map { String($0).lowercased() }
    let normalizedID = id.lowercased()
    let idSuffix = normalizedID.split(separator: ".").last.map(String.init)
    let normalizedOutput = output.lowercased()
    let normalizedKeywords = keywords.map { $0.lowercased() }

    if idSuffix == token || titleWords.contains(token) {
      return 0
    }
    if normalizedOutput.hasPrefix("\(token)(") {
      return 1
    }
    if normalizedKeywords.contains(token) {
      return 2
    }
    if title.lowercased().localizedStandardContains(token) {
      return 3
    }
    if normalizedOutput.localizedStandardContains(token) {
      return 4
    }
    if normalizedKeywords.joined(separator: " ").localizedStandardContains(token) {
      return 5
    }

    return nil
  }
}

enum ClipRecordActionResolver {
  static func actions(for record: ClipRecord) -> [ClipRecordAction] {
    colorActions(for: record)
  }

  static func hasActions(for record: ClipRecord) -> Bool {
    !actions(for: record).isEmpty
  }

  static func filteredActions(for record: ClipRecord, query: String) -> [ClipRecordAction] {
    actions(for: record)
      .enumerated()
      .compactMap { index, action -> (index: Int, action: ClipRecordAction, score: Int)? in
        guard let score = action.matchScore(for: query) else {
          return nil
        }

        return (index, action, score)
      }
      .sorted {
        if $0.score == $1.score {
          return $0.index < $1.index
        }

        return $0.score < $1.score
      }
      .map(\.action)
  }

  private static func colorActions(for record: ClipRecord) -> [ClipRecordAction] {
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
        colorFormat: conversion.colorFormat
      )
    }
  }
}
