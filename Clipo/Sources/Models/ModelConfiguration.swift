import Foundation
import SwiftData

func createModelContainer() -> ModelContainer {
  let appName = Constants.appName
  let modelContainer: ModelContainer
  let appSupportURL = Constants.appSupportURL
  let dataDirectoryURL = appSupportURL.appendingPathComponent("Data")
  let fileURL = dataDirectoryURL.appendingPathComponent("\(appName).store")

  // Create a schema for your model
  let schema = Schema([ClipRecord.self, ClipSpace.self, FileRecord.self])

  do {
    // Create the directory if it doesn't exist
    try FileManager.default.createDirectory(
      at: dataDirectoryURL, withIntermediateDirectories: true, attributes: nil)

    // Create our `ModelConfiguration
    let defaultConfiguration = ModelConfiguration(appName, schema: schema, url: fileURL)

    do {
      // Create our `ModelContainer`
      modelContainer = try ModelContainer(
        for: schema,
        //   migrationPlan: MigrationPlan.self,
        configurations: defaultConfiguration
      )

    } catch {
      fatalError("Could not initialise the container…")
    }
  } catch {
    fatalError("Could not find/create \(appName) folder in Application Support")
  }

  return modelContainer
}
