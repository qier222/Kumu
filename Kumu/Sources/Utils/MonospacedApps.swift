struct MonospacedApps {
  static let apps = [
    // Code Editor
    "com.microsoft.VSCode",  // VSCode
    "com.todesktop.230313mzl4w4u92",  // Cursor
    "dev.zed.Zed",  // Zed
    "com.coteditor.CotEditor",  // CotEditor
    "com.apple.dt.Xcode",  // Xcode
    "com.google.android.studio",  // Android Studio
    "com.trae.app",  // Trae
    "dev.kiro.desktop",  // Kiro
    "com.jetbrains.intellij",  // IntelliJ IDEA
    "com.jetbrains.WebStorm",  // WebStorm
    "com.jetbrains.PhpStorm",  // PhpStorm
    "com.jetbrains.pycharm",  // PyCharm
    "com.jetbrains.goland",  // GoLand
    "com.jetbrains.CLion",  // CLion

    // Terminal
    "com.apple.Terminal",  // Terminal
    "com.googlecode.iterm2",  // iTerm2
    "com.mitchellh.ghostty",  // Ghostty
    "dev.warp.Warp-Stable",  // Warp
    "org.alacritty",  // Alacritty
    "net.kovidgoyal.kitty",  // Kitty
    "com.termius-dmg.mac",  // Termius
    "com.termius.mac",  // Termius via App Store
    "org.tabby",  // Tabby
  ]

  static func isMonospaced(bundleId: String) -> Bool {
    return apps.contains(bundleId)
  }
}
