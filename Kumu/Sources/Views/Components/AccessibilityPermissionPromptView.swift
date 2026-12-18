import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class AccessibilityPermissionPromptModel {
  var isWaitingForPermission = false
  var isPermissionGranted = false
  var hasRequestedSystemPrompt = false
  let isPreviewMode: Bool

  init(isPreviewMode: Bool = false) {
    self.isPreviewMode = isPreviewMode
  }
}

struct AccessibilityPermissionPromptView: View {
  static let preferredWidth: CGFloat = 380

  let model: AccessibilityPermissionPromptModel
  let onOpenSystemSettings: () -> Void
  let onCopyToPasteboard: () -> Void
  let onDone: () -> Void

  @ObservedObject private var l10n = L10n.shared

  private var titleText: String {
    if model.isPermissionGranted {
      return l10n["accessibility.permission.granted_title"]
    }
    return l10n["accessibility.permission.title"]
  }

  private var subtitleText: String {
    if model.isPermissionGranted {
      return String(format: l10n["accessibility.permission.granted_message"], Constants.appName)
    }
    return String(format: l10n["accessibility.permission.message"], Constants.appName)
  }

  private var steps: [String] {
    [
      l10n["accessibility.permission.step1"],
      l10n["accessibility.permission.step2"],
      String(format: l10n["accessibility.permission.step3"], Constants.appName),
    ]
  }

  private var restartHintText: String {
    String(format: l10n["accessibility.permission.restart_hint"], Constants.appName)
  }

  var body: some View {
    GlassEffectContainer(spacing: 12) {
      VStack(spacing: 0) {
        VStack(alignment: .leading, spacing: 18) {
          AccessibilityPermissionPromptAppIcon(isGranted: model.isPermissionGranted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 30)
            .padding(.bottom, 4)

          VStack(alignment: .leading, spacing: 8) {
            Text(titleText)
              .font(.system(size: 22, weight: .bold))
              .foregroundStyle(.primary)
              .fixedSize(horizontal: false, vertical: true)

            Text(subtitleText)
              .font(.system(size: 13.5))
              .foregroundStyle(.secondary)
              .lineSpacing(4)
              .fixedSize(horizontal: false, vertical: true)
          }

          if !model.isPermissionGranted {
            VStack(alignment: .leading, spacing: 10) {
              ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                AccessibilityPermissionStepRow(number: index + 1, text: step)
              }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
              RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.primary.opacity(0.05))
            )
            .overlay(
              RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            )

            if model.isWaitingForPermission {
              HStack(spacing: 8) {
                ProgressView()
                  .controlSize(.small)

                Text(l10n["accessibility.permission.waiting"])
                  .font(.system(size: 12.5, weight: .medium))
                  .foregroundStyle(.secondary)
              }
              .padding(.top, 2)
              .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HStack(alignment: .top, spacing: 6) {
              Image(systemName: "info.circle")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .padding(.top, 1.5)

              Text(restartHintText)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .padding(.horizontal, 26)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .overlay {
          WindowDragRegion()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
        }

        actionBar
          .padding(.horizontal, 20)
          .padding(.top, 6)
          .padding(.bottom, 20)
      }
    }
    .animation(.snappy(duration: 0.25), value: model.isPermissionGranted)
    .animation(.snappy(duration: 0.2), value: model.isWaitingForPermission)
    .glassEffect(.regular, in: .rect(cornerRadius: 24))
    .clipShape(.rect(cornerRadius: 24))
    .padding(1)
    .frame(width: Self.preferredWidth)
    .fixedSize(horizontal: false, vertical: true)
  }

  @ViewBuilder
  private var actionBar: some View {
    if model.isPermissionGranted {
      Button(action: onDone) {
        Text(l10n["general.ok"])
          .lineLimit(1)
          .font(.system(size: 13, weight: .semibold))
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(.glassProminent)
      .buttonBorderShape(.capsule)
      .controlSize(.large)
      .keyboardShortcut(.defaultAction)
    } else {
      HStack(spacing: 10) {
        Button(action: onCopyToPasteboard) {
          Text(l10n["accessibility.permission.copy_only"])
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 6)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.large)

        Button(action: onOpenSystemSettings) {
          Label(l10n["accessibility.permission.open_settings"], systemImage: "gearshape")
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .keyboardShortcut(.defaultAction)
      }
    }
  }
}

private struct AccessibilityPermissionStepRow: View {
  let number: Int
  let text: String

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Text("\(number)")
        .font(.system(size: 11, weight: .bold, design: .rounded))
        .foregroundStyle(Color.accentColor)
        .frame(width: 20, height: 20)
        .background(
          Circle()
            .fill(Color.accentColor.opacity(0.14))
        )

      Text(text)
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 1)
    }
  }
}

private struct AccessibilityPermissionPromptAppIcon: View {
  let isGranted: Bool

  private var appIcon: NSImage {
    NSApplication.shared.applicationIconImage
      ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundleURL.path)
  }

  var body: some View {
    ZStack(alignment: .bottomTrailing) {
      Image(nsImage: appIcon)
        .resizable()
        .scaledToFit()
        .frame(width: 72, height: 72)
        .shadow(color: .black.opacity(0.16), radius: 12, y: 5)

      Image(systemName: isGranted ? "checkmark.circle.fill" : "accessibility")
        .font(.system(size: isGranted ? 24 : 15, weight: .semibold))
        .foregroundStyle(.white)
        .frame(width: 26, height: 26)
        .background(
          Circle()
            .fill(isGranted ? Color.green : Color.accentColor)
        )
        .overlay(
          Circle()
            .strokeBorder(.background, lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
        .offset(x: 4, y: 4)
        .contentTransition(.symbolEffect(.replace))
    }
  }
}
