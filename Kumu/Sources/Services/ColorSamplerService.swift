import AppKit
import Defaults
import Logging

final class ColorSamplerService {
  private let logger = Logger(label: Constants.loggerLabel("color-sampler-service"))
  private let clipRecordStorageService: ClipRecordStorageService
  private let usageStatsStorageService: UsageStatsStorageService
  private let soundEffectService: SoundEffectService
  private let source = ClipRecordSource(
    name: Constants.appName,
    bundleId: Constants.bundleIdentifier
  )

  private var colorSampler: NSColorSampler?
  private var isSampling = false

  init(
    clipRecordStorageService: ClipRecordStorageService,
    usageStatsStorageService: UsageStatsStorageService,
    soundEffectService: SoundEffectService
  ) {
    self.clipRecordStorageService = clipRecordStorageService
    self.usageStatsStorageService = usageStatsStorageService
    self.soundEffectService = soundEffectService
  }

  @MainActor
  func pickColorFromScreen() {
    guard !isSampling else {
      logger.info("🎨 已有取色任务进行中，忽略重复请求")
      return
    }

    logger.info("🎨 打开屏幕取色器")
    isSampling = true
    NSApp.activate(ignoringOtherApps: true)

    let sampler = NSColorSampler()
    colorSampler = sampler

    sampler.show { [weak self] color in
      Task { @MainActor [weak self] in
        guard let self else { return }
        self.handlePickedColor(color)
      }
    }
  }

  @MainActor
  private func handlePickedColor(_ color: NSColor?) {
    defer {
      colorSampler = nil
      isSampling = false
    }

    guard let color else {
      logger.info("🫥 用户取消了屏幕取色")
      return
    }

    guard let colorPayload = makeColorPayload(from: color) else {
      logger.error("❌ 取色结果无法转换为 sRGB，已取消保存")
      return
    }

    let didWriteToPasteboard = writeToPasteboard(colorPayload.text)
    if didWriteToPasteboard {
      soundEffectService.playCopySoundEffect()
    } else {
      logger.error("❌ 颜色值写入剪贴板失败，但仍会保留到历史记录")
    }

    Task {
      let recordID = await clipRecordStorageService.addColor(
        source: source,
        text: colorPayload.text,
        color: colorPayload.rgba,
        colorFormat: colorPayload.colorFormat
      )

      if didWriteToPasteboard {
        await usageStatsStorageService.recordCopy(
          source: source,
          contentType: .color,
          recordID: recordID
        )
      }
    }
  }

  private func makeColorPayload(from color: NSColor) -> (
    text: String, rgba: String, colorFormat: ColorFormat
  )? {
    guard let sRGBColor = color.usingColorSpace(.sRGB) else {
      return nil
    }

    let preferredFormat = Defaults[.screenColorOutputFormat]
    let preferredText = ColorUtils.formatColorString(from: sRGBColor, format: preferredFormat)
    let fallbackText = ColorUtils.formatColorString(from: sRGBColor, format: .hex)
    guard let text = preferredText ?? fallbackText,
      let rgba = ColorUtils.rgbaString(from: sRGBColor)
    else {
      return nil
    }

    return (
      text: text,
      rgba: rgba,
      colorFormat: preferredText == nil ? .hex : preferredFormat
    )
  }

  @discardableResult
  private func writeToPasteboard(_ text: String) -> Bool {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    let success = pasteboard.setString(text, forType: .string)

    guard success else {
      return false
    }

    PasteboardMarker.mark(pasteboard)
    logger.info("✅ 颜色值已写入剪贴板: \(text)")
    return true
  }
}
