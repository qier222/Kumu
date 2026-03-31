import ProjectDescription

let sparkleFeedURL = "https://getkumu.com/sparkle/updates.xml"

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

          // Sparkle
          "SUFeedURL": .string(sparkleFeedURL),
          "SUPublicEDKey": "LpAMr3TVsgkXOa5aA/n5rFHQ1yhwwUGkx0TIK5iXVw8=",
          "SUEnableAutomaticChecks": true,
          "SUVerifyUpdateBeforeExtraction": true,
          "SUShowReleaseNotes": true,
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
        .external(name: "Sparkle"),
      ],
      settings: .settings(
        base: [
          "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
          "SWIFT_MODULE_NAME": "Kumu",
        ],
        configurations: [
          .debug(name: "Debug", xcconfig: "Configs/Debug.xcconfig"),
          .release(name: "Release", xcconfig: "Configs/Release.xcconfig"),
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
