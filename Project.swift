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
      deploymentTargets: .macOS("26.0"),
      infoPlist: .extendingDefault(
        with: [
          // 隐藏 Dock 图标
          "LSUIElement": true,
          // App Store 分类，Xcode 会在 App Category 中显示。
          "LSApplicationCategoryType": "public.app-category.productivity",
          // 声明未使用非豁免加密，避免每次提交时重复填写出口合规问卷。
          "ITSAppUsesNonExemptEncryption": false,
          // 基础显示信息
          "CFBundleDisplayName": "Kumu",
          "CFBundleName": "Kumu",
          "CFBundleShortVersionString": "$(MARKETING_VERSION)",
          "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
          // 声明卡片内部拖拽类型，避免系统 drop 过程中丢失自定义载荷
          "UTExportedTypeDeclarations": [
            [
              "UTTypeConformsTo": ["public.data"],
              "UTTypeDescription": "Kumu Clip Record ID",
              "UTTypeIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER).clip-record-id",
            ],
          ],
          // 版权信息
          "NSHumanReadableCopyright": "Copyright © 2026 0xTangerine Studio. All rights reserved.",
        ]
      ),
      sources: ["Kumu/Sources/**"],
      resources: ["Kumu/Resources/**"],
      scripts: [
        .post(
          path: "scripts/prepareFFmpegForDistribution.sh",
          name: "Prepare FFmpeg for Distribution",
          inputPaths: [
            "Kumu/Resources/FFmpeg/ffmpeg",
            "Kumu/FFmpeg.entitlements",
          ],
          basedOnDependencyAnalysis: false
        ),
      ],
      dependencies: [
        .external(name: "Logging"),
        .external(name: "SwiftSoup"),
        .external(name: "Defaults"),
        .external(name: "KeyboardShortcuts"),
        .external(name: "SwiftUIIntrospect"),
        .external(name: "LaunchAtLogin"),
        .external(name: "PermissionFlow"),
      ],
      settings: .settings(
        base: [
          "CODE_SIGN_ENTITLEMENTS": "Kumu/Kumu.entitlements",
          "DEVELOPMENT_TEAM[sdk=macosx*]": "J8L5FR7WZ3",
          "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.productivity",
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
              "EXCLUDED_SOURCE_FILE_NAMES": "KumuDebug.storekit",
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
      deploymentTargets: .macOS("26.0"),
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
  ],
  schemes: [
    .scheme(
      name: "Kumu",
      shared: true,
      buildAction: .buildAction(targets: [.target("Kumu")]),
      testAction: .targets(
        [.testableTarget(target: .target("KumuTests"))],
        configuration: .debug
      ),
      runAction: .runAction(
        configuration: .debug,
        executable: .executable(.target("Kumu")),
        options: .options(
          storeKitConfigurationPath: .relativeToRoot("Kumu/Resources/StoreKit/KumuDebug.storekit")
        )
      ),
      archiveAction: .archiveAction(configuration: .release),
      profileAction: .profileAction(
        configuration: .release,
        executable: .executable(.target("Kumu"))
      ),
      analyzeAction: .analyzeAction(configuration: .debug)
    ),
  ]
)
