import AppKit
import SwiftUI

struct AccessibilityPermissionPromptView: View {
  static let preferredWidth: CGFloat = 330

  let onDirectPaste: () -> Void
  let onCopyToPasteboard: () -> Void

  @ObservedObject private var l10n = L10n.shared

  private var titleText: String {
    String(format: l10n["accessibility.permission.title"], Constants.appName)
  }

  private var bodyParagraphs: [String] {
    String(format: l10n["accessibility.permission.message"], Constants.appName)
      .components(separatedBy: "\n\n")
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
  }

  var body: some View {
    GlassEffectContainer(spacing: 12) {
      VStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 18) {
          AccessibilityPermissionPromptAppIcon()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 34)
            .padding(.bottom, 14)

          VStack(alignment: .leading, spacing: 16) {
            Text(titleText)
              .font(.system(size: 24, weight: .bold))
              .foregroundStyle(.primary)
              .fixedSize(horizontal: false, vertical: true)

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
        }
        .padding(.horizontal, 28)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .overlay {
          WindowDragRegion()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
        }

        HStack(spacing: 8) {
          Button(action: onCopyToPasteboard) {
            Text(l10n["menu.copy"])
              .lineLimit(1)
              .minimumScaleFactor(0.85)
              .font(.system(size: 13, weight: .semibold))
              .frame(maxWidth: .infinity, minHeight: 36)
          }
          .buttonStyle(.glass)
          .buttonBorderShape(.capsule)
          .controlSize(.regular)

          Button(action: onDirectPaste) {
            Text(l10n["accessibility.permission.direct_paste"])
              .lineLimit(1)
              .minimumScaleFactor(0.85)
              .font(.system(size: 13, weight: .semibold))
              .frame(maxWidth: .infinity, minHeight: 36)
          }
          .buttonStyle(.glassProminent)
          .buttonBorderShape(.capsule)
          .controlSize(.regular)
          .keyboardShortcut(.defaultAction)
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
  }
}

private struct AccessibilityPermissionPromptAppIcon: View {
  private var appIcon: NSImage {
    NSApplication.shared.applicationIconImage
      ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundleURL.path)
  }

  var body: some View {
    Image(nsImage: appIcon)
      .resizable()
      .scaledToFit()
      .frame(width: 82, height: 82)
      .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
  }
}
