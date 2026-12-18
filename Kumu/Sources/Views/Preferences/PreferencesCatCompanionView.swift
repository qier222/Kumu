import AppKit
import Defaults
import Logging
import SwiftUI

struct PreferencesCatCompanionView: View {
    @ObservedObject private var l10n = L10n.shared
    @Default(.showCatCompanion) private var showCatCompanion: Bool
    @Default(.catCompanionVariant) private var catCompanionVariant: CatCompanionVariant
    @State private var firstFramesByVariant: [CatCompanionVariant: NSImage] = [:]
    private let logger = Logger(label: Constants.loggerLabel("cat-companion.preferences"))

    var body: some View {
        Form {
            Section {
                Toggle(l10n["prefs.cat_companion_show"], isOn: $showCatCompanion)
            }

            Section {
                HStack(spacing: 10) {
                    ForEach(CatCompanionVariant.allCases, id: \.self) { variant in
                        CatCompanionVariantButton(
                            title: variant.displayName(languageCode: l10n.effectiveLanguage),
                            image: firstFramesByVariant[variant],
                            isSelected: catCompanionVariant == variant,
                            isEnabled: showCatCompanion
                        ) {
                            catCompanionVariant = variant
                        }
                    }
                }
                .disabled(!showCatCompanion)
            } header: {
                Text(l10n["prefs.cat_companion_color"])
            }
        }
        .formStyle(.grouped)
        .task {
            await loadFirstFramesIfNeeded()
        }
    }

    @MainActor
    private func loadFirstFramesIfNeeded() {
        guard firstFramesByVariant.isEmpty else { return }

        let spriteSheets = CatSpriteSheet.loadAll(logger: logger)
        var loadedFrames: [CatCompanionVariant: NSImage] = [:]

        for variant in CatCompanionVariant.allCases {
            guard
                let spriteSheet = spriteSheets.first(where: { $0.id == variant.spriteSheetID }),
                let idleBlinkAction = spriteSheet.actions.first(where: {
                    $0.id == CatSpriteCatalog.idleBlinkActionID
                }),
                let firstFrame = spriteSheet.frames(for: idleBlinkAction).first
            else {
                logger.error("未找到设置页小猫首帧: \(variant.resourceName)")
                continue
            }

            loadedFrames[variant] = firstFrame
        }

        firstFramesByVariant = loadedFrames
    }
}

private struct CatCompanionVariantButton: View {
    let title: String
    let image: NSImage?
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                if let image {
                    Image(nsImage: image)
                        .interpolation(.none)
                        .resizable()
                        .frame(
                            width: CatCompanionVariantPreviewLayout.sideLength,
                            height: CatCompanionVariantPreviewLayout.sideLength
                        )
                        .offset(x: CatCompanionVariantPreviewLayout.imageXOffset)
                } else {
                    Color.clear
                        .frame(
                            width: CatCompanionVariantPreviewLayout.sideLength,
                            height: CatCompanionVariantPreviewLayout.sideLength
                        )
                }

                Text(title)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(isEnabled ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .overlay(selectionOverlay)
            .contentShape(.rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var selectionOverlay: some View {
        Group {
            if isSelected {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.accentColor.opacity(isEnabled ? 0.9 : 0.35), lineWidth: 2)
            }
        }
    }
}

private enum CatCompanionVariantPreviewLayout {
    static let scale: CGFloat = 2
    static let sideLength = CGFloat(CatSpriteCatalog.frameSize) * scale

    // 首帧可见区域为 24px，右侧透明 8px；2x 预览时右移 8pt 让可见内容居中。
    static let imageXOffset: CGFloat = 4 * scale
}
