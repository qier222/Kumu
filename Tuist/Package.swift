// swift-tools-version: 6.0
import PackageDescription

#if TUIST
  import struct ProjectDescription.PackageSettings

  let packageSettings = PackageSettings(
    productTypes: [
      "Logging": .framework
    ]
  )
#endif

let package = Package(
  name: "Kumu",
  dependencies: [
    .package(url: "https://github.com/apple/swift-log", from: "1.6.4"),
    .package(url: "https://github.com/scinfu/SwiftSoup.git", from: "2.10.3"),
    .package(url: "https://github.com/will-lumley/FaviconFinder.git", from: "5.1.5"),
    .package(url: "https://github.com/sindresorhus/Defaults", from: "9.0.2"),
    .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.3.0"),
    .package(url: "https://github.com/siteline/swiftui-introspect", from: "1.4.0-beta.4"),
    .package(url: "https://github.com/sindresorhus/LaunchAtLogin-Modern", from: "1.1.0"),
    .package(url: "https://github.com/jaywcjlove/PermissionFlow.git", from: "1.0.0"),
  ]
)
