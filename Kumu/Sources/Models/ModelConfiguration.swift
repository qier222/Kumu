import Foundation
import Logging
import SwiftData

private let modelLogger = Logger(label: Constants.loggerLabel("model-configuration"))

struct ModelContainerInitializationResult {
  let container: ModelContainer
  let isUsingInMemoryFallback: Bool
}

func createModelContainer() -> ModelContainer {
  createModelContainerWithStatus().container
}

func createModelContainerWithStatus() -> ModelContainerInitializationResult {
  let appName = Constants.appName
  let appSupportURL = Constants.appSupportURL
  let dataDirectoryURL = appSupportURL.appendingPathComponent("Data")
  let fileURL = dataDirectoryURL.appendingPathComponent("\(appName).store")
  let schema = Schema([ClipRecord.self, ClipSpace.self, FileRecord.self, UsageEvent.self])

  do {
    try FileManager.default.createDirectory(
      at: dataDirectoryURL, withIntermediateDirectories: true, attributes: nil)

    let persistentConfiguration = ModelConfiguration(appName, schema: schema, url: fileURL)
    let persistentContainer = try ModelContainer(
      for: schema,
      configurations: persistentConfiguration
    )
    modelLogger.info("✅ SwiftData persistent store ready: \(fileURL.path)")
    return ModelContainerInitializationResult(
      container: persistentContainer,
      isUsingInMemoryFallback: false
    )
  } catch {
    modelLogger.error("❌ Failed to create persistent SwiftData store: \(error.localizedDescription)")
  }

  do {
    let inMemoryConfiguration = ModelConfiguration(
      "\(appName)-fallback",
      schema: schema,
      isStoredInMemoryOnly: true
    )
    let inMemoryContainer = try ModelContainer(
      for: schema,
      configurations: inMemoryConfiguration
    )
    modelLogger.warning("⚠️ Falling back to in-memory SwiftData store; clipboard history will not persist.")
    return ModelContainerInitializationResult(
      container: inMemoryContainer,
      isUsingInMemoryFallback: true
    )
  } catch {
    preconditionFailure("Unable to create fallback in-memory SwiftData store: \(error.localizedDescription)")
  }
}
