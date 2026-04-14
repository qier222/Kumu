import ProjectDescription

let project = Project(
  name: "Kumu",
  targets: [
    .target(
      name: "Kumu",
      destinations: .macOS,
      product: .app,
      productName: "Kumu",
      bundleId: "${PRODUCT_BUNDLE_IDENTIFIER}",
      infoPlist: .extendingDefault(
        with: [
          // Hide the app in the Dock
          "LSUIElement": true,
          // Add human-readable copyright information
          "NSHumanReadableCopyright": "Copyright © 2026 0xTangerine Studio. All rights reserved.",
        ]
      ),
      sources: ["Kumu/Sources/**"],
      resources: ["Kumu/Resources/**"],
      dependencies: [
        .external(name: "Logging"),
        .external(name: "SwiftSoup"),
        .external(name: "FaviconFinder"),
        .external(name: "Defaults"),
        .external(name: "KeyboardShortcuts"),
        .external(name: "SwiftUIIntrospect"),
        .external(name: "LaunchAtLogin"),
      ],
      settings: .settings(
        base: [
          "CODE_SIGN_ENTITLEMENTS": "Kumu/Kumu.entitlements",
          "DEVELOPMENT_TEAM[sdk=macosx*]": "J8L5FR7WZ3",
          "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
          "SWIFT_MODULE_NAME": "Kumu",
        ],
        configurations: [
          .debug(
            name: "Debug",
            settings: [
              "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIconDebug",
              "CODE_SIGN_IDENTITY[sdk=macosx*]": "Apple Development",
            ],
            xcconfig: "Configs/Debug.xcconfig"
          ),
          .release(
            name: "Release",
            settings: [
              "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
              "CODE_SIGN_IDENTITY[sdk=macosx*]": "Apple Development",
              "ENABLE_HARDENED_RUNTIME": "YES",
            ],
            xcconfig: "Configs/Release.xcconfig"
          ),
        ]
      )
    ),
    .target(
      name: "KumuTests",
      destinations: .macOS,
      product: .unitTests,
      productName: "Kumu-Debug",
      bundleId: "KumuTests",
      infoPlist: .default,
      sources: ["Kumu/Tests/**"],
      resources: [],
      dependencies: [.target(name: "Kumu")],
      settings: .settings(
        configurations: [
          .debug(name: "Debug", xcconfig: "Configs/Debug.xcconfig"),
          .release(name: "Release", xcconfig: "Configs/Release.xcconfig"),
        ]
      )
    ),
  ]
)
