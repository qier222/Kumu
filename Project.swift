import ProjectDescription

let project = Project(
  name: "Clipo",
  targets: [
    .target(
      name: "Clipo",
      destinations: .macOS,
      product: .app,
      bundleId: "dev.tuist.Clipo",
      infoPlist: .default,
      sources: ["Clipo/Sources/**"],
      resources: ["Clipo/Resources/**"],
      dependencies: [
        .external(name: "Logging")
      ]
    ),
    .target(
      name: "ClipoTests",
      destinations: .macOS,
      product: .unitTests,
      bundleId: "dev.tuist.ClipoTests",
      infoPlist: .default,
      sources: ["Clipo/Tests/**"],
      resources: [],
      dependencies: [.target(name: "Clipo")]
    ),
  ]
)
