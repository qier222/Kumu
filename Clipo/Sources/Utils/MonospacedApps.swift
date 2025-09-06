struct MonospacedApps {
  static let apps = [
    // Code Editor
    "com.microsoft.VSCode",  // VSCode
    "com.todesktop.230313mzl4w4u92",  // Cursor
    "dev.zed.Zed",  // Zed
    "com.coteditor.CotEditor",  // CotEditor
    "com.apple.dt.Xcode",  // Xcode
    "com.google.android.studio",  // Android Studio

    // Terminal
    "com.apple.Terminal",  // Terminal
    "com.googlecode.iterm2",  // iTerm2
    "com.mitchellh.ghostty",  // Ghostty
    "dev.warp.Warp-Stable",  // Warp
  ]

  static func isMonospaced(bundleId: String) -> Bool {
    return apps.contains(bundleId)
  }
}
