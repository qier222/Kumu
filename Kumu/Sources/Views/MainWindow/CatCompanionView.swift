import AppKit
import Logging
import SwiftUI

struct CatCompanionView: View {
  let variant: CatCompanionVariant
  let actionID: CatSpriteAction.ID
  private let sideLength: CGFloat

  @State private var frames: [NSImage] = []
  @State private var frameDuration: TimeInterval = CatCompanionAnimation.defaultFrameDuration
  @State private var currentFrameIndex = 0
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
    Group {
      if let frame = currentFrame {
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
      await runAnimation()
    }
  }

  private var animationKey: CatCompanionAnimationKey {
    CatCompanionAnimationKey(variant: variant, actionID: actionID)
  }

  private var currentFrame: NSImage? {
    guard frames.indices.contains(currentFrameIndex) else { return nil }
    return frames[currentFrameIndex]
  }

  @MainActor
  private func runAnimation() async {
    loadFrames()

    guard frames.count > 1 else {
      return
    }

    while !Task.isCancelled {
      do {
        try await Task.sleep(for: .seconds(frameDuration))
      } catch {
        return
      }

      guard !Task.isCancelled, !frames.isEmpty else {
        return
      }
      currentFrameIndex = (currentFrameIndex + 1) % frames.count
    }
  }

  @MainActor
  private func loadFrames() {
    guard let spriteSheet = CatSpriteSheet.load(id: variant.spriteSheetID, logger: logger) else {
      frames = []
      currentFrameIndex = 0
      logger.error("未找到小猫雪碧图: \(variant.resourceName)")
      return
    }

    guard
      let action = spriteSheet.actions.first(where: { $0.id == actionID })
        ?? spriteSheet.actions.first(where: { $0.id == CatSpriteCatalog.idleBlinkActionID })
    else {
      frames = []
      currentFrameIndex = 0
      logger.error("小猫雪碧图缺少目标动作: \(variant.resourceName), actionID: \(actionID)")
      return
    }

    frameDuration = CatCompanionAnimation.frameDuration(for: action)
    frames = spriteSheet.frames(for: action)
    currentFrameIndex = 0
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
