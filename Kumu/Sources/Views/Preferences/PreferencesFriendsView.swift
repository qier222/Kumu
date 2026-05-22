import SwiftUI

private struct FriendApp {
  let name: String
  let description: String
  let iconAsset: String
  let storeURL: URL

  init(name: String, description: String, iconAsset: String, storeURLString: String) {
    self.name = name
    self.description = description
    self.iconAsset = iconAsset
    self.storeURL = URL(string: storeURLString)!
  }
}

private let friendApps: [FriendApp] = [
  FriendApp(
    name: "TrueLAN - Menu Bar Translator",
    description: "AI-powered menu bar translator with OCR, text selection, and voice reading.",
    iconAsset: "TrueLAN",
    storeURLString: "https://apps.apple.com/app/truelan-menu-bar-translator/id6758234983"
  ),
]

struct PreferencesFriendsView: View {
  @ObservedObject private var l10n = L10n.shared

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        Text(l10n["prefs.friends_desc"])
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.bottom, 4)

        ForEach(friendApps.indices, id: \.self) { index in
          FriendAppCard(app: friendApps[index])
        }
      }
      .padding(20)
    }
  }
}

private struct FriendAppCard: View {
  let app: FriendApp
  @State private var isHovered = false

  var body: some View {
    Button {
      NSWorkspace.shared.open(app.storeURL)
    } label: {
      HStack(spacing: 14) {
        AppIconView(assetName: app.iconAsset)

        VStack(alignment: .leading, spacing: 4) {
          Text(app.name)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.primary)
            .lineLimit(1)

          Text(app.description)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }

        Spacer()

        Image(systemName: "arrow.up.right.circle")
          .font(.system(size: 18))
          .foregroundStyle(.secondary)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 12)
      .background(
        RoundedRectangle(cornerRadius: 10)
          .fill(Color(NSColor.controlBackgroundColor))
          .overlay(
            RoundedRectangle(cornerRadius: 10)
              .strokeBorder(Color.primary.opacity(isHovered ? 0.12 : 0.06), lineWidth: 1)
          )
          .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
      )
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
  }
}

private struct AppIconView: View {
  let assetName: String

  var body: some View {
    Group {
      if let nsImage = NSImage(named: assetName) {
        Image(nsImage: nsImage)
          .resizable()
          .interpolation(.high)
      } else {
        placeholderIcon
      }
    }
    .frame(width: 52, height: 52)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
  }

  private var placeholderIcon: some View {
    RoundedRectangle(cornerRadius: 12, style: .continuous)
      .fill(Color.secondary.opacity(0.15))
      .overlay(
        Image(systemName: "app.fill")
          .font(.system(size: 22))
          .foregroundStyle(.secondary.opacity(0.4))
      )
  }
}
