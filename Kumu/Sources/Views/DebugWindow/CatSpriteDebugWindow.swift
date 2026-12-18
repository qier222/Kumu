import AppKit
import Logging
import SwiftUI

public struct CatSpriteDebugWindow: View {
  @State private var spriteSheets: [CatSpriteSheet] = []
  @State private var previewScale: Double = 1
  @State private var speedMultiplier: Double = CatSpriteCatalog.companionSpeedMultiplier
  private let logger = Logger(label: "kumu.cat-sprite-debug-window")
  private let columns = [
    GridItem(.adaptive(minimum: 168, maximum: 220), spacing: 12, alignment: .top)
  ]

  public init() {}

  public var body: some View {
    Group {
      if spriteSheets.isEmpty {
        missingResourceView
      } else {
        content(for: spriteSheets)
      }
    }
    .frame(minWidth: 760, minHeight: 520)
    .task {
      await loadSpriteSheetIfNeeded()
    }
  }

  private func content(for spriteSheets: [CatSpriteSheet]) -> some View {
    VStack(alignment: .leading, spacing: 14) {
      header(for: spriteSheets)

      ScrollView {
        LazyVStack(alignment: .leading, spacing: 18) {
          ForEach(spriteSheets) { spriteSheet in
            VStack(alignment: .leading, spacing: 10) {
              sheetHeader(for: spriteSheet)

              LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(spriteSheet.actions) { action in
                  CatSpriteActionCard(
                    action: action,
                    frames: spriteSheet.frames(for: action),
                    previewScale: CGFloat(previewScale),
                    speedMultiplier: speedMultiplier
                  )
                }
              }
            }
          }
        }
        .padding(.bottom, 16)
      }
    }
    .padding(16)
  }

  private func header(for spriteSheets: [CatSpriteSheet]) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        VStack(alignment: .leading, spacing: 4) {
          Text("猫咪雪碧图 Catalog")
            .font(.title3.weight(.semibold))

          Text("\(spriteSheets.count) 张雪碧图 · \(totalActionCount(in: spriteSheets)) 个动作")
          .font(.caption)
          .foregroundStyle(.secondary)
        }

        Spacer(minLength: 16)
      }

      HStack(spacing: 16) {
        Picker("预览大小", selection: $previewScale) {
          Text("1x").tag(1.0)
          Text("2x").tag(2.0)
          Text("3x").tag(3.0)
          Text("4x").tag(4.0)
          Text("5x").tag(5.0)
        }
        .pickerStyle(.segmented)
        .frame(width: 220)

        HStack(spacing: 8) {
          Text("播放速度 \(speedText)")
            .font(.caption)
            .foregroundStyle(.secondary)

          Slider(value: $speedMultiplier, in: 0.5...2.0, step: 0.25)
            .frame(width: 160)
        }
      }
    }
  }

  private func sheetHeader(for spriteSheet: CatSpriteSheet) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(spriteSheet.title)
        .font(.headline)

      Text(
        "PNG \(spriteSheet.pixelWidth)x\(spriteSheet.pixelHeight) · 单帧 \(spriteSheet.frameSize)x\(spriteSheet.frameSize) · \(spriteSheet.actions.count) 个动作 · 底部 \(spriteSheet.emptyRowCount) 行为空白"
      )
      .font(.caption)
      .foregroundStyle(.secondary)
    }
  }

  private var missingResourceView: some View {
    VStack(spacing: 10) {
      Image(systemName: "photo.on.rectangle.angled")
        .font(.system(size: 36))
        .foregroundStyle(.secondary)

      Text("未找到猫咪雪碧图资源")
        .font(.headline)

      Text("请确认 catalog 中的 PNG 已包含在应用资源中。")
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .padding(24)
  }

  private var speedText: String {
    String(format: "%.2gx", speedMultiplier)
  }

  @MainActor
  private func loadSpriteSheetIfNeeded() {
    guard spriteSheets.isEmpty else { return }
    spriteSheets = CatSpriteSheet.loadAll(logger: logger)
  }

  private func totalActionCount(in spriteSheets: [CatSpriteSheet]) -> Int {
    spriteSheets.reduce(0) { $0 + $1.actions.count }
  }
}

private struct CatSpriteActionCard: View {
  let action: CatSpriteAction
  let frames: [NSImage]
  let previewScale: CGFloat
  let speedMultiplier: Double

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      AnimatedSpritePreview(
        frames: frames,
        frameDuration: action.frameDuration,
        previewScale: previewScale,
        speedMultiplier: speedMultiplier
      )
      .frame(maxWidth: .infinity, alignment: .center)

      VStack(alignment: .leading, spacing: 2) {
        Text(action.title)
          .font(.callout.weight(.medium))
          .lineLimit(1)
          .minimumScaleFactor(0.85)

        Text("第 \(action.displayRow) 行 · \(action.frameCount) 帧")
          .font(.caption)
          .foregroundStyle(.secondary)

        Text(action.note)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(2)
      }
    }
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    .overlay(
      RoundedRectangle(cornerRadius: 8)
        .stroke(.quaternary, lineWidth: 1)
    )
  }
}

private struct AnimatedSpritePreview: View {
  let frames: [NSImage]
  let frameDuration: TimeInterval
  let previewScale: CGFloat
  let speedMultiplier: Double

  var body: some View {
    TimelineView(.animation(minimumInterval: effectiveFrameDuration)) { timeline in
      if let frame = frame(at: timeline.date) {
        Image(nsImage: frame)
          .interpolation(.none)
          .resizable()
          .frame(width: sideLength, height: sideLength)
          .background(.background, in: RoundedRectangle(cornerRadius: 6))
          .overlay(
            RoundedRectangle(cornerRadius: 6)
              .stroke(.quaternary, lineWidth: 1)
          )
      }
    }
    .frame(width: sideLength, height: sideLength)
  }

  private var sideLength: CGFloat {
    32 * previewScale
  }

  private var effectiveFrameDuration: TimeInterval {
    CatSpriteCatalog.effectiveFrameDuration(
      frameDuration: frameDuration,
      speedMultiplier: speedMultiplier
    )
  }

  private func frame(at date: Date) -> NSImage? {
    guard !frames.isEmpty else { return nil }

    let index = Int(date.timeIntervalSinceReferenceDate / effectiveFrameDuration) % frames.count
    return frames[index]
  }
}
