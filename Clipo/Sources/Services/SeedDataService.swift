import AppKit
import Defaults
import Foundation
import Logging
import SwiftData

struct SeedDataService {
  private let logger = Logger(label: "com.getclipo.seed-data-service")
  let modelContext: ModelContext

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func seedIfNeeded() {
    if Defaults[.hasSeededSampleData] {
      logger.info("🧪 Seed skipped: already seeded")
      return
    }

    do {
      try modelContext.transaction {
        // Create a demo space
        let demoSpace = ClipSpace(name: "Quick Start", icon: "🚀", iconType: .emoji)
        modelContext.insert(demoSpace)

        let appName = Constants.appName
        let bundleId = Bundle.main.bundleIdentifier ?? "Unknown"

        let now = Date()

        let text1 = ClipRecord(
          id: UUID(), type: .text,
          lastPasteAt: now.addingTimeInterval(-1),
          space: demoSpace,
          sourceApp: appName,
          sourceAppBundleId: bundleId,
          text: "1. Press ⌘⇧V to open this panel.",
          textCount: 28,
          hiddenInHistory: true,
        )
        let text2 = ClipRecord(
          id: UUID(), type: .text,
          lastPasteAt: now.addingTimeInterval(-2),
          space: demoSpace,
          sourceApp: appName,
          sourceAppBundleId: bundleId,
          text: "2. Double-click any card to instantly paste it where you're working.",
          textCount: 28,
          hiddenInHistory: true)
        let text3 = ClipRecord(
          id: UUID(), type: .text,
          lastPasteAt: now.addingTimeInterval(-3),
          space: demoSpace,
          sourceApp: appName,
          sourceAppBundleId: bundleId,
          text:
            "3. We'd love to hear from you! For any questions or feedback, please email us at support@getclipo.com.",
          textCount: 28,
          hiddenInHistory: true
        )

        modelContext.insert(text1)
        modelContext.insert(text2)
        modelContext.insert(text3)
      }
      Defaults[.hasSeededSampleData] = true
      logger.info("✅ Seed data created successfully")
    } catch {
      logger.error("❌ Failed to seed data: \(error)")
    }
  }
}
