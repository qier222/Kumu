// swift-tools-version: 6.0
import PackageDescription

#if TUIST
  import struct ProjectDescription.PackageSettings

  let packageSettings = PackageSettings(
    // Customize the product types for specific package product
    // Default is .staticFramework
    // productTypes: ["Alamofire": .framework,]
    productTypes: [
      "Logging": .framework
    ]
  )
#endif

let package = Package(
  name: "Clipo",
  dependencies: [
    // Add your own dependencies here:
    // .package(url: "https://github.com/Alamofire/Alamofire", from: "5.0.0"),
    // You can read more about dependencies here: https://docs.tuist.io/documentation/tuist/dependencies
    .package(url: "https://github.com/apple/swift-log", from: "1.6.4"),
    .package(url: "https://github.com/scinfu/SwiftSoup.git", from: "2.10.3"),
    .package(url: "https://github.com/sindresorhus/Defaults", from: "9.0.2"),
    .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.3.0"),
    .package(url: "https://github.com/siteline/swiftui-introspect", from: "1.4.0-beta.4"),
    .package(url: "https://github.com/sindresorhus/LaunchAtLogin-Modern", from: "1.1.0"),
    .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.7.1"),
  ]
)
