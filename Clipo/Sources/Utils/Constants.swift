import Foundation

struct Constants {
  static let appName = "Clipo"
  static let appSupportURL = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask
  )
  .first!
}
