import ProjectDescription

let project = Project(
  name: "Clipo",
  targets: [
    .target(
      name: "Clipo",
      destinations: .macOS,
      product: .app,
      bundleId: "com.qier222.Clipo",
      infoPlist: .extendingDefault(
        with: [
          "LSUIElement": false,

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
          "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES"
        ]
      )
    ),
    .target(
      name: "ClipoTests",
      destinations: .macOS,
      product: .unitTests,
      bundleId: "com.qier222.ClipoTests",
      infoPlist: .default,
      sources: ["Clipo/Tests/**"],
      resources: [],
      dependencies: [.target(name: "Clipo")]
    ),
  ]
)
