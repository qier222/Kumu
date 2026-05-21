import AppKit
import SwiftUI

struct PixelCatDonationPromptView: View {
  static let preferredWidth: CGFloat = 330

  let store: PixelCatDonationStore
  let onAdopted: () -> Void

  @ObservedObject private var l10n = L10n.shared

  private var bodyParagraphs: [String] {
    l10n["donation.pixel_cat.body"]
      .components(separatedBy: "\n\n")
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
  }

  var body: some View {
    GlassEffectContainer(spacing: 12) {
      VStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 18) {
          PixelCatDonationCatPreview()
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 34)
            .padding(.bottom, 14)

          VStack(alignment: .leading, spacing: 16) {
            Text(l10n["donation.pixel_cat.title"])
              .font(.system(size: 24, weight: .bold))
              .foregroundStyle(.primary)

            VStack(alignment: .leading, spacing: 16) {
              ForEach(bodyParagraphs, id: \.self) { paragraph in
                Text(paragraph)
                  .font(.system(size: 14))
                  .foregroundStyle(.secondary)
                  .lineSpacing(6)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
          }

          if let errorMessage = store.errorMessage {
            Text(String(format: l10n["donation.pixel_cat.purchase_error"], errorMessage))
              .font(.caption)
              .foregroundStyle(.red)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .padding(.horizontal, 28)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .overlay {
          WindowDragRegion()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
        }

        VStack(spacing: 8) {
          Button {
            Task {
              let adopted = await store.purchase()
              if adopted {
                onAdopted()
              }
            }
          } label: {
            HStack(spacing: 6) {
              if store.isPurchasing {
                ProgressView()
                  .controlSize(.small)
              }
              Text(l10n["donation.pixel_cat.adopt_button"])
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            }
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 36)
          }
          .buttonStyle(.glassProminent)
          .buttonBorderShape(.capsule)
          .controlSize(.regular)
          .disabled(store.isPurchasing || store.isRestoring)
          .keyboardShortcut(.defaultAction)

          Button {
            Task {
              let restored = await store.restorePurchases()
              if restored {
                onAdopted()
              }
            }
          } label: {
            HStack(spacing: 6) {
              if store.isRestoring {
                ProgressView()
                  .controlSize(.small)
              }
              Text(l10n["donation.pixel_cat.restore_button"])
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 22)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .disabled(store.isPurchasing || store.isRestoring)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 20)
      }
    }
    .glassEffect(.regular, in: .rect(cornerRadius: 24))
    .clipShape(.rect(cornerRadius: 24))
    .padding(1)
    .frame(width: Self.preferredWidth)
    .fixedSize(horizontal: false, vertical: true)
    .task {
      await store.loadProductIfNeeded()
    }
  }
}

struct PixelCatDonationCatPreview: View {
  private let spacing: CGFloat
  private let cats: [(variant: CatCompanionVariant, actionID: CatSpriteAction.ID)] = [
    (.orange, CatSpriteCatalog.idleBlinkActionID),
    (.cream, CatSpriteCatalog.eatingActionID),
    (.grey, CatSpriteCatalog.boxWagTailActionID),
    (.white, CatSpriteCatalog.sleepyActionID),
  ]

  init(spacing: CGFloat = 12) {
    self.spacing = spacing
  }

  var body: some View {
    HStack(spacing: spacing) {
      ForEach(Array(cats.enumerated()), id: \.offset) { _, cat in
        CatCompanionView(variant: cat.variant, actionID: cat.actionID)
          .frame(
            width: CGFloat(CatSpriteCatalog.frameSize),
            height: CGFloat(CatSpriteCatalog.frameSize)
          )
      }
    }
    .frame(height: CGFloat(CatSpriteCatalog.frameSize))
  }
}
