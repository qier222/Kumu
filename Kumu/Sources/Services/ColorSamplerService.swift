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
    let previousFrontmostApplicationProcessIdentifier = NSWorkspace.shared.frontmostApplication?
      .processIdentifier

    let sampler = NSColorSampler()
    colorSampler = sampler

    sampler.show { [weak self] color in
      MainActor.assumeIsolated { [weak self] in
        self?.handlePickedColor(color)
      }
    }

    // 启动系统取色后尽快把焦点还给原前台应用，避免已打开的偏好设置窗口抢到最前。
    restoreFrontmostApplicationIfNeeded(
      processIdentifier: previousFrontmostApplicationProcessIdentifier)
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

  @MainActor
  private func restoreFrontmostApplicationIfNeeded(processIdentifier: pid_t?) {
    guard let processIdentifier,
      processIdentifier != ProcessInfo.processInfo.processIdentifier
    else {
      return
    }

    RunLoop.main.perform { [weak self] in
      MainActor.assumeIsolated {
        guard let self, self.isSampling,
          let application = NSWorkspace.shared.runningApplications.first(where: {
            $0.processIdentifier == processIdentifier
          })
        else {
          return
        }

        if #available(macOS 14.0, *) {
          NSApp.yieldActivation(to: application)
        }

        application.activate(options: [])
        self.logger.debug("🎯 已将焦点还给取色前的前台应用")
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
