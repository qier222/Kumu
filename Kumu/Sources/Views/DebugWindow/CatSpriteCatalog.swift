import AppKit
import ImageIO
import Logging

struct CatSpriteCatalog {
  static let resourceSubdirectory = "Sprites"
  static let frameSize = 32
  static let companionSpeedMultiplier = 0.5
  static let minimumFrameDuration: TimeInterval = 0.04
  static let idleActionID = 0
  static let idleBlinkActionID = 1
  static let sleepyActionID = 4
  static let boxPeekOutActionID = 9
  static let boxWagTailActionID = 11
  static let eatingActionID = 13
  static let boxLyingDownActionID = 10
  static let lickingActionID = 19

  static let sheets: [CatSpriteSheetDefinition] = [
    CatSpriteSheetDefinition(
      id: "original",
      title: "Original",
      resourceName: "CatActionsSprite",
      actionCount: 22
    ),
    CatSpriteSheetDefinition(
      id: "grey",
      title: "Grey",
      resourceName: "CatGreySprite",
      actionCount: 18
    ),
    CatSpriteSheetDefinition(
      id: "orange",
      title: "Orange",
      resourceName: "CatOrangeSprite",
      actionCount: 18
    ),
    CatSpriteSheetDefinition(
      id: "white",
      title: "White",
      resourceName: "CatWhiteSprite",
      actionCount: 18
    ),
  ]

  static let actions: [CatSpriteAction] = [
    CatSpriteAction(
      row: 0,
      title: "idle",
      note: "基础待机循环，小猫自然站立。",
      frameCount: 10,
      frameDuration: 0.12
    ),
    CatSpriteAction(
      row: 1,
      title: "idle blink",
      note: "待机时眨眼，用于降低静止状态的机械感。",
      frameCount: 10,
      frameDuration: 0.12
    ),
    CatSpriteAction(
      row: 2,
      title: "sleeping",
      note: "侧躺睡觉，可用于长时间无交互状态。",
      frameCount: 4,
      frameDuration: 0.16
    ),
    CatSpriteAction(
      row: 3,
      title: "dance",
      note: "开心摆动身体，适合成功反馈或庆祝状态。",
      frameCount: 4,
      frameDuration: 0.16
    ),
    CatSpriteAction(
      row: 4,
      title: "sleepy",
      note: "犯困张望，适合弱提醒或疲惫状态。",
      frameCount: 8,
      frameDuration: 0.12
    ),
    CatSpriteAction(
      row: 5,
      title: "excited",
      note: "兴奋挥爪，适合积极反馈或等待完成后的提示。",
      frameCount: 12,
      frameDuration: 0.1
    ),
    CatSpriteAction(
      row: 6,
      title: "lying down",
      note: "趴下休息，语义比 sleeping 更轻。",
      frameCount: 12,
      frameDuration: 0.12
    ),
    CatSpriteAction(
      row: 7,
      title: "sad",
      note: "失落低头，可用于失败或空结果状态。",
      frameCount: 9,
      frameDuration: 0.1
    ),
    CatSpriteAction(
      row: 8,
      title: "crying",
      note: "哭泣动作，适合错误或强失败反馈。",
      frameCount: 4,
      frameDuration: 0.12
    ),
    CatSpriteAction(
      row: 9,
      title: "box - peek out",
      note: "从纸箱探头，适合隐藏内容出现或探索场景。",
      frameCount: 12,
      frameDuration: 0.1
    ),
    CatSpriteAction(
      row: 10,
      title: "box - lying down",
      note: "纸箱内趴伏，用于休息或低活动状态。",
      frameCount: 4,
      frameDuration: 0.16
    ),
    CatSpriteAction(
      row: 11,
      title: "box - wag tail",
      note: "纸箱内摇尾巴，适合轻量等待或温和反馈。",
      frameCount: 4,
      frameDuration: 0.16
    ),
    CatSpriteAction(
      row: 12,
      title: "surprised",
      note: "惊讶抖动，适合突发提示或状态变化。",
      frameCount: 12,
      frameDuration: 0.1
    ),
    CatSpriteAction(
      row: 13,
      title: "eating",
      note: "进食动作，可用于处理中或补充能量类语义。",
      frameCount: 15,
      frameDuration: 0.08
    ),
    CatSpriteAction(
      row: 14,
      title: "waiting",
      note: "坐姿等待，适合普通加载或排队状态。",
      frameCount: 6,
      frameDuration: 0.14
    ),
    CatSpriteAction(
      row: 15,
      title: "refusing",
      note: "拒绝或摇摆表达，用于不可执行或取消语义。",
      frameCount: 13,
      frameDuration: 0.09
    ),
    CatSpriteAction(
      row: 16,
      title: "angry",
      note: "生气脸红，适合严重失败或警告反馈。",
      frameCount: 9,
      frameDuration: 0.12
    ),
    CatSpriteAction(
      row: 17,
      title: "shy",
      note: "害羞伸展，可用于温和确认或可爱反馈。",
      frameCount: 12,
      frameDuration: 0.1
    ),
    CatSpriteAction(
      row: 18,
      title: "disdain",
      note: "低头不屑，适合否定或不满意状态。",
      frameCount: 4,
      frameDuration: 0.16
    ),
    CatSpriteAction(
      row: 19,
      title: "licking",
      note: "舔舐整理，适合轻松待机或恢复状态。",
      frameCount: 11,
      frameDuration: 0.1
    ),
    CatSpriteAction(
      row: 20,
      title: "sick - IV drip",
      note: "打点滴生病，适合异常、恢复或受限状态。",
      frameCount: 5,
      frameDuration: 0.14
    ),
    CatSpriteAction(
      row: 21,
      title: "sick - fever",
      note: "发烧不适，适合错误后的弱化或故障状态。",
      frameCount: 4,
      frameDuration: 0.16
    ),
  ]

  static func effectiveFrameDuration(
    frameDuration: TimeInterval,
    speedMultiplier: Double
  ) -> TimeInterval {
    let normalizedMultiplier = max(speedMultiplier, Double.leastNonzeroMagnitude)
    return max(minimumFrameDuration, frameDuration / normalizedMultiplier)
  }
}

struct CatSpriteSheetDefinition: Identifiable {
  let id: String
  let title: String
  let resourceName: String
  let actionCount: Int

  var actions: [CatSpriteAction] {
    Array(CatSpriteCatalog.actions.prefix(actionCount))
  }
}

struct CatSpriteSheet: Identifiable {
  let id: String
  let title: String
  let pixelWidth: Int
  let pixelHeight: Int
  let frameSize: Int
  let emptyRowCount: Int
  let actions: [CatSpriteAction]
  private let framesByActionID: [CatSpriteAction.ID: [NSImage]]

  func frames(for action: CatSpriteAction) -> [NSImage] {
    framesByActionID[action.id] ?? []
  }

  @MainActor
  private static var cachedSheetsByID: [String: CatSpriteSheet] = [:]

  @MainActor
  static func load(id: String, logger: Logger) -> CatSpriteSheet? {
    if let cached = cachedSheetsByID[id] {
      return cached
    }

    guard let definition = CatSpriteCatalog.sheets.first(where: { $0.id == id }),
      let sheet = load(definition: definition, logger: logger)
    else {
      return nil
    }

    cachedSheetsByID[id] = sheet
    return sheet
  }

  @MainActor
  static func loadAll(logger: Logger) -> [CatSpriteSheet] {
    CatSpriteCatalog.sheets.compactMap { definition in
      load(id: definition.id, logger: logger)
    }
  }

  @MainActor
  private static func load(
    definition: CatSpriteSheetDefinition,
    logger: Logger
  ) -> CatSpriteSheet? {
    guard let url = Bundle.main.url(
      forResource: definition.resourceName,
      withExtension: "png",
      subdirectory: CatSpriteCatalog.resourceSubdirectory
    ) ?? Bundle.main.url(forResource: definition.resourceName, withExtension: "png") else {
      logger.error("未找到猫咪雪碧图资源 \(definition.resourceName).png")
      return nil
    }

    guard
      let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else {
      logger.error("无法解码猫咪雪碧图资源: \(url.path)")
      return nil
    }

    let frameColumns = cgImage.width / CatSpriteCatalog.frameSize
    let rowSlots = cgImage.height / CatSpriteCatalog.frameSize
    let actions = definition.actions.filter { $0.row < rowSlots }
    let framesByActionID = Dictionary(uniqueKeysWithValues: actions.map { action in
      let frameCount = min(action.frameCount, frameColumns)
      let frames = (0..<frameCount).compactMap { column in
        makeFrameImage(from: cgImage, row: action.row, column: column)
      }
      return (action.id, frames)
    })

    return CatSpriteSheet(
      id: definition.id,
      title: definition.title,
      pixelWidth: cgImage.width,
      pixelHeight: cgImage.height,
      frameSize: CatSpriteCatalog.frameSize,
      emptyRowCount: max(0, rowSlots - actions.count),
      actions: actions,
      framesByActionID: framesByActionID
    )
  }

  @MainActor
  private static func makeFrameImage(from cgImage: CGImage, row: Int, column: Int) -> NSImage? {
    let frameSize = CatSpriteCatalog.frameSize
    let cropRect = CGRect(
      x: column * frameSize,
      y: row * frameSize,
      width: frameSize,
      height: frameSize
    )

    guard let croppedImage = cgImage.cropping(to: cropRect) else { return nil }

    return NSImage(
      cgImage: croppedImage,
      size: CGSize(width: CGFloat(frameSize), height: CGFloat(frameSize))
    )
  }
}

struct CatSpriteAction: Identifiable {
  let row: Int
  let title: String
  let note: String
  let frameCount: Int
  let frameDuration: TimeInterval

  var id: Int { row }
  var displayRow: Int { row + 1 }
}
