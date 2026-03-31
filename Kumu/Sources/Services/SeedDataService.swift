import Defaults
import Foundation
import Logging
import SwiftData

struct SeedDataService {
  private let logger = Logger(label: Constants.loggerLabel("seed-data-service"))
  private let modelContainer: ModelContainer

  init(modelContainer: ModelContainer) {
    self.modelContainer = modelContainer
  }

  func seedIfNeeded() async {
    if Defaults[.hasSeededSampleData] {
      logger.info("🧪 Seed skipped: already seeded")
      return
    }

    do {
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        let examplesSpace = ClipSpace(name: "Quick Start", icon: "🚀", iconType: .emoji)
        modelContext.insert(examplesSpace)

        let appName = Constants.appName
        let bundleId = Constants.bundleIdentifier

        let now = Date()

        let text1Text =
          "Press ⌘⇧V to open your panel, then just double-click any card to instantly paste it where you're working."
        let text1 = ClipRecord(
          id: UUID(), type: .text,
          lastPasteAt: now.addingTimeInterval(-1),
          space: examplesSpace,
          sourceApp: appName,
          sourceAppBundleId: bundleId,
          text: text1Text,
          textCount: text1Text.count,
          hiddenInHistory: true,
        )

        let text2Text =
          "We'd love to hear from you! For any questions or feedback, please email us at \(Constants.supportEmail)."
        let text2 = ClipRecord(
          id: UUID(), type: .text,
          lastPasteAt: now.addingTimeInterval(-2),
          space: examplesSpace,
          sourceApp: appName,
          sourceAppBundleId: bundleId,
          text: text2Text,
          textCount: text2Text.count,
          hiddenInHistory: true
        )

        modelContext.insert(text1)
        modelContext.insert(text2)
      }
      Defaults[.hasSeededSampleData] = true
      logger.info("✅ Seed data created successfully")
    } catch {
      logger.error("❌ Failed to seed data: \(error)")
    }
  }
}
