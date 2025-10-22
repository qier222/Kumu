import ProjectDescription

let project = Project(
  name: "Clipo",
  targets: [
    .target(
      name: "Clipo",
      destinations: .macOS,
      product: .app,
      productName: "${PRODUCT_NAME}",
      bundleId: "${PRODUCT_BUNDLE_IDENTIFIER}",
      infoPlist: .extendingDefault(
        with: [
          // Hide the app in the Dock
          "LSUIElement": true,

          // Sparkle
          "SUFeedURL": "https://getclipo.com/sparkle/updates.xml",
          "SUPublicEDKey": "LpAMr3TVsgkXOa5aA/n5rFHQ1yhwwUGkx0TIK5iXVw8=",
          "SUEnableAutomaticChecks": true,
          "SUVerifyUpdateBeforeExtraction": true,
          "SUShowReleaseNotes": true,
        ]
      ),
      sources: ["Clipo/Sources/**"],
      resources: ["Clipo/Resources/**"],
      dependencies: [
        .external(name: "Logging"),
        .external(name: "SwiftSoup"),
        .external(name: "Defaults"),
        .external(name: "KeyboardShortcuts"),
        .external(name: "SwiftUIIntrospect"),
        .external(name: "LaunchAtLogin"),
        .external(name: "Sparkle"),
      ],
      settings: .settings(
        base: [
          "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
          "SWIFT_MODULE_NAME": "Clipo",
        ],
        configurations: [
          .debug(name: "Debug", xcconfig: "Configs/Debug.xcconfig"),
          .release(name: "Release", xcconfig: "Configs/Release.xcconfig"),
        ]
      )
    ),
    .target(
      name: "ClipoTests",
      destinations: .macOS,
      product: .unitTests,
      productName: "Clipo-Debug",
      bundleId: "ClipoTests",
      infoPlist: .default,
      sources: ["Clipo/Tests/**"],
      resources: [],
      dependencies: [.target(name: "Clipo")],
      settings: .settings(
        configurations: [
          .debug(name: "Debug", xcconfig: "Configs/Debug.xcconfig"),
          .release(name: "Release", xcconfig: "Configs/Release.xcconfig"),
        ]
      )
    ),
  ]
)
