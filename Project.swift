import ProjectDescription

let project = Project(
  name: "Kumu",
  targets: [
    .target(
      name: "Kumu",
      destinations: .macOS,
      product: .app,
      productName: "${PRODUCT_NAME}",
      bundleId: "${PRODUCT_BUNDLE_IDENTIFIER}",
      infoPlist: .extendingDefault(
        with: [
          // Hide the app in the Dock
          "LSUIElement": true,
        ]
      ),
      sources: ["Kumu/Sources/**"],
      resources: ["Kumu/Resources/**"],
      dependencies: [
        .external(name: "Logging"),
        .external(name: "SwiftSoup"),
        .external(name: "Defaults"),
        .external(name: "KeyboardShortcuts"),
        .external(name: "SwiftUIIntrospect"),
        .external(name: "LaunchAtLogin"),
      ],
      settings: .settings(
        base: [
          "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
          "SWIFT_MODULE_NAME": "Kumu",
        ],
        configurations: [
          .debug(
            name: "Debug",
            settings: [
              "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIconDebug",
            ],
            xcconfig: "Configs/Debug.xcconfig"
          ),
          .release(
            name: "Release",
            settings: [
              "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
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
