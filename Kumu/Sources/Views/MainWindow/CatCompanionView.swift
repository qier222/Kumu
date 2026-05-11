import AppKit
import Logging
import SwiftUI

struct CatCompanionView: View {
  let variant: CatCompanionVariant
  let actionID: CatSpriteAction.ID
  private let sideLength: CGFloat

  @State private var frames: [NSImage] = []
  @State private var frameDuration: TimeInterval = CatCompanionAnimation.defaultFrameDuration
  @State private var animationStartDate = Date()
  private let logger = Logger(label: Constants.loggerLabel("cat-companion.view"))

  init(
    variant: CatCompanionVariant,
    actionID: CatSpriteAction.ID,
    sideLength: CGFloat = CGFloat(CatSpriteCatalog.frameSize)
  ) {
    self.variant = variant
    self.actionID = actionID
    self.sideLength = sideLength
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: frameDuration)) { timeline in
      if let frame = frame(at: timeline.date) {
        Image(nsImage: frame)
          .interpolation(.none)
          .resizable()
          .frame(width: sideLength, height: sideLength)
      } else {
        Color.clear
          .frame(width: sideLength, height: sideLength)
      }
    }
    .frame(width: sideLength, height: sideLength)
    .task(id: animationKey) {
      loadFrames()
    }
  }

  private var animationKey: CatCompanionAnimationKey {
    CatCompanionAnimationKey(variant: variant, actionID: actionID)
  }

  private func frame(at date: Date) -> NSImage? {
    guard !frames.isEmpty else { return nil }

    let elapsedTime = max(0, date.timeIntervalSince(animationStartDate))
    let index = Int(elapsedTime / frameDuration) % frames.count
    return frames[index]
  }

  private func loadFrames() {
    let spriteSheets = CatSpriteSheet.loadAll(logger: logger)

    guard let spriteSheet = spriteSheets.first(where: { $0.id == variant.spriteSheetID }) else {
      frames = []
      logger.error("未找到小猫雪碧图: \(variant.resourceName)")
      return
    }

    guard
      let action = spriteSheet.actions.first(where: { $0.id == actionID })
        ?? spriteSheet.actions.first(where: { $0.id == CatSpriteCatalog.idleBlinkActionID })
    else {
      frames = []
      logger.error("小猫雪碧图缺少目标动作: \(variant.resourceName), actionID: \(actionID)")
      return
    }

    animationStartDate = .now
    frameDuration = CatCompanionAnimation.frameDuration(for: action)
    frames = spriteSheet.frames(for: action)
  }
}

private struct CatCompanionAnimationKey: Equatable {
  let variant: CatCompanionVariant
  let actionID: CatSpriteAction.ID
}

private enum CatCompanionAnimation {
  static var defaultFrameDuration: TimeInterval {
    guard
      let idleBlinkAction = CatSpriteCatalog.actions.first(where: {
        $0.id == CatSpriteCatalog.idleBlinkActionID
      })
    else {
      return CatSpriteCatalog.minimumFrameDuration
    }

    return frameDuration(for: idleBlinkAction)
  }

  static func frameDuration(for action: CatSpriteAction) -> TimeInterval {
    CatSpriteCatalog.effectiveFrameDuration(
      frameDuration: action.frameDuration,
      speedMultiplier: CatSpriteCatalog.companionSpeedMultiplier
    )
  }
}
