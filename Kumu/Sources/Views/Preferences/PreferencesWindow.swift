import AppKit
import Logging
import SwiftUI

struct PreferencesWindow: View {
  @Environment(AppState.self) private var appState
  @ObservedObject private var l10n = L10n.shared
  @State private var donationStore = PixelCatDonationStore.shared

  var body: some View {
    NavigationSplitView {
      VStack(spacing: 0) {
        List(selection: selectedTabBinding) {
          Section {
            ForEach(sidebarTabs, id: \.self) { tab in
              PreferencesSidebarRow(tab: tab)
                .tag(tab)
            }
          }
        }
        .listStyle(.sidebar)

        if !donationStore.isAdopted {
          PreferencesDonationSidebarCard()
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
        }
      }
      .navigationSplitViewColumnWidth(200)
    } detail: {
      preferenceView(for: appState.selectedPreferenceTab)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(appState.selectedPreferenceTab.title)
    }
    .navigationSplitViewColumnWidth(.infinity)
    .toolbar(removing: .sidebarToggle)
    .frame(width: 660, height: 490)
    .task {
      await donationStore.refreshCurrentEntitlements()
      if !donationStore.isAdopted, appState.selectedPreferenceTab == .catCompanion {
        appState.selectedPreferenceTab = .general
      }
    }
  }

  private var sidebarTabs: [PreferenceTab] {
    PreferenceTab.allCases.filter { tab in
      tab != .catCompanion || donationStore.isAdopted
    }
  }

  private var selectedTabBinding: Binding<PreferenceTab?> {
    Binding(
      get: { appState.selectedPreferenceTab },
      set: { appState.selectedPreferenceTab = $0 ?? .general }
    )
  }

  @ViewBuilder
  private func preferenceView(for tab: PreferenceTab) -> some View {
    switch tab {
    case .general:
      PreferencesGeneralView()
    case .catCompanion:
      PreferencesCatCompanionView()
    case .ignoreRules:
      PreferencesIgnoreRulesView()
    case .shortcuts:
      PreferencesShortcutsView()
    case .friends:
      PreferencesFriendsView()
    case .about:
      PreferencesAboutView()
    }
  }
}

enum PreferenceTab: String, CaseIterable, Hashable {
  case general = "general"
  case ignoreRules = "ignoreRules"
  case shortcuts = "shortcut"
  case catCompanion = "catCompanion"
  case friends = "friends"
  case about = "about"

  var title: String {
    switch self {
    case .general:
      return L10n.shared["prefs.general"]
    case .catCompanion:
      return L10n.shared["prefs.cat_companion"]
    case .ignoreRules:
      return L10n.shared["prefs.ignore_rules"]
    case .shortcuts:
      return L10n.shared["prefs.shortcuts"]
    case .friends:
      return L10n.shared["prefs.friends"]
    case .about:
      return String(format: L10n.shared["general.about_app"], Constants.appName)
    }
  }

  var icon: String {
    switch self {
    case .general:
      return "gearshape.fill"
    case .catCompanion:
      return "pawprint.fill"
    case .ignoreRules:
      return "slash.circle.fill"
    case .shortcuts:
      return "command.circle.fill"
    case .friends:
      return "heart.fill"
    case .about:
      return "info.circle.fill"
    }
  }

  var color: Color {
    switch self {
    case .general:
      return .gray
    case .catCompanion:
      return .pink
    case .ignoreRules:
      return .orange
    case .shortcuts:
      return .indigo
    case .friends:
      return .pink
    case .about:
      return .green
    }
  }
}

private struct PreferencesDonationSidebarCard: View {
  @ObservedObject private var l10n = L10n.shared
  @State private var donationStore = PixelCatDonationStore.shared
  @State private var catVariant = CatCompanionVariant.allCases.randomElement() ?? CatCompanionVariant.defaultVariant
  @State private var isHovered = false
  private let catSideLength = CGFloat(CatSpriteCatalog.frameSize)

  var body: some View {
    Button {
      guard !donationStore.isAdopted else { return }
      PixelCatDonationPromptPresenter.shared.showFromSettings()
    } label: {
      HStack(alignment: .bottom, spacing: 5) {
        PreferencesSidebarCatPreviewView(
          variant: catVariant,
          actionID: CatSpriteCatalog.boxPeekOutActionID,
          isHovered: isHovered,
          sideLength: catSideLength
        )

        Text(
          donationStore.isAdopted
            ? l10n["prefs.pixel_cat_adoption_sidebar_adopted"]
            : l10n["prefs.pixel_cat_adoption_sidebar_cta"]
        )
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(.primary)
        .lineLimit(1)
        .minimumScaleFactor(0.85)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.vertical, 4)
      .padding(.horizontal, 6)
      .contentShape(.capsule)
    }
    .buttonStyle(.plain)
    .disabled(donationStore.isAdopted)
    .opacity(donationStore.isAdopted ? 0.72 : 1)
    .onHover { isHovered = $0 }
    .task {
      await donationStore.refreshCurrentEntitlements()
    }
    .accessibilityLabel(
      donationStore.isAdopted
        ? l10n["prefs.pixel_cat_adoption_sidebar_adopted"]
        : l10n["prefs.pixel_cat_adoption_sidebar_cta"]
    )
  }
}

private struct PreferencesSidebarCatPreviewView: View {
  let variant: CatCompanionVariant
  let actionID: CatSpriteAction.ID
  let isHovered: Bool
  let sideLength: CGFloat

  @State private var frames: [NSImage] = []
  @State private var frameDuration: TimeInterval = CatSpriteCatalog.minimumFrameDuration
  @State private var currentFrameIndex = 0
  @State private var playbackTask: Task<Void, Never>?
  private let logger = Logger(label: Constants.loggerLabel("preferences-sidebar-cat-preview"))

  var body: some View {
    spriteImage(currentFrame)
    .frame(width: sideLength, height: sideLength)
    .task(id: animationKey) {
      loadFrames()
    }
    .onChange(of: isHovered, initial: true) { _, newValue in
      updatePlayback(for: newValue)
    }
    .onDisappear {
      playbackTask?.cancel()
      playbackTask = nil
    }
  }

  private var animationKey: PreferencesSidebarCatAnimationKey {
    PreferencesSidebarCatAnimationKey(variant: variant, actionID: actionID)
  }

  private var currentFrame: NSImage? {
    guard frames.indices.contains(currentFrameIndex) else { return frames.first }
    return frames[currentFrameIndex]
  }

  private var frameDurationNanoseconds: UInt64 {
    UInt64(max(CatSpriteCatalog.minimumFrameDuration, frameDuration) * 1_000_000_000)
  }

  private func spriteImage(_ frame: NSImage?) -> some View {
    Group {
      if let frame {
        Image(nsImage: frame)
          .interpolation(.none)
          .resizable()
      } else {
        Color.clear
      }
    }
    .frame(width: sideLength, height: sideLength)
  }

  private func loadFrames() {
    let spriteSheets = CatSpriteSheet.loadAll(logger: logger)

    guard let spriteSheet = spriteSheets.first(where: { $0.id == variant.spriteSheetID }) else {
      frames = []
      logger.error("未找到侧边栏小猫雪碧图: \(variant.resourceName)")
      return
    }

    guard
      let action = spriteSheet.actions.first(where: { $0.id == actionID })
        ?? spriteSheet.actions.first(where: { $0.id == CatSpriteCatalog.idleBlinkActionID })
    else {
      frames = []
      logger.error("侧边栏小猫雪碧图缺少目标动作: \(variant.resourceName), actionID: \(actionID)")
      return
    }

    frameDuration = CatSpriteCatalog.effectiveFrameDuration(
      frameDuration: action.frameDuration,
      speedMultiplier: CatSpriteCatalog.companionSpeedMultiplier
    )
    frames = spriteSheet.frames(for: action)
    currentFrameIndex = 0

    updatePlayback(for: isHovered)
  }

  private func updatePlayback(for isHovered: Bool) {
    if isHovered {
      playForwardOnce()
    } else {
      playBackwardToFirstFrame()
    }
  }

  private func playForwardOnce() {
    playbackTask?.cancel()
    playbackTask = Task { @MainActor in
      guard frames.count > 1 else {
        currentFrameIndex = 0
        playbackTask = nil
        return
      }

      let lastFrameIndex = frames.count - 1
      currentFrameIndex = min(max(0, currentFrameIndex), lastFrameIndex)

      guard currentFrameIndex < lastFrameIndex else {
        playbackTask = nil
        return
      }

      for index in (currentFrameIndex + 1)...lastFrameIndex {
        try? await Task.sleep(nanoseconds: frameDurationNanoseconds)
        guard !Task.isCancelled else { return }
        currentFrameIndex = index
      }

      playbackTask = nil
    }
  }

  private func playBackwardToFirstFrame() {
    playbackTask?.cancel()
    playbackTask = Task { @MainActor in
      guard frames.count > 1 else {
        currentFrameIndex = 0
        playbackTask = nil
        return
      }

      let lastFrameIndex = frames.count - 1
      currentFrameIndex = min(max(0, currentFrameIndex), lastFrameIndex)

      guard currentFrameIndex > 0 else {
        currentFrameIndex = 0
        playbackTask = nil
        return
      }

      for index in stride(from: currentFrameIndex - 1, through: 0, by: -1) {
        try? await Task.sleep(nanoseconds: frameDurationNanoseconds)
        guard !Task.isCancelled else { return }
        currentFrameIndex = index
      }

      guard !Task.isCancelled else { return }
      playbackTask = nil
    }
  }
}

private struct PreferencesSidebarCatAnimationKey: Equatable {
  let variant: CatCompanionVariant
  let actionID: CatSpriteAction.ID
}

private struct PreferencesSidebarRow: View {
  @ObservedObject private var l10n = L10n.shared
  let tab: PreferenceTab

  var body: some View {
    Label {
      Text(tab.title)
        .font(.system(size: 13))
        .padding(.leading, 2)
    } icon: {
      ZStack {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(tab.color.gradient)
          .frame(width: 24, height: 24)
        Image(systemName: tab.icon)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.white)
      }
    }
  }
}
