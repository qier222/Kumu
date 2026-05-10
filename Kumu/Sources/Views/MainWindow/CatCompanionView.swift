import AppKit
import Logging
import SwiftUI

struct CatCompanionView: View {
  let variant: CatCompanionVariant

  @State private var frames: [NSImage] = []
  @State private var frameDuration: TimeInterval = CatCompanionAnimation.defaultFrameDuration
  private let logger = Logger(label: Constants.loggerLabel("cat-companion.view"))
  private let sideLength = CGFloat(CatSpriteCatalog.frameSize)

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
    .task(id: variant) {
      loadFrames()
    }
  }

  private func frame(at date: Date) -> NSImage? {
    guard !frames.isEmpty else { return nil }

    let index = Int(date.timeIntervalSinceReferenceDate / frameDuration) % frames.count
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
      let idleBlinkAction = spriteSheet.actions.first(where: {
        $0.id == CatSpriteCatalog.idleBlinkActionID
      })
    else {
      frames = []
      logger.error("小猫雪碧图缺少待机眨眼动作: \(variant.resourceName)")
      return
    }

    frameDuration = CatCompanionAnimation.frameDuration(for: idleBlinkAction)
    frames = spriteSheet.frames(for: idleBlinkAction)
  }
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
      speedMultiplier: CatSpriteCatalog.previewHalfSpeedMultiplier
    )
  }
}
