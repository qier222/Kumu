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
          "LSUIElement": false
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
      ]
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
