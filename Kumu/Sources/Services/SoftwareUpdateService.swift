import AppKit
import Combine
import Foundation
import Logging
import Sparkle

final class SoftwareUpdateService: NSObject, ObservableObject, SPUStandardUserDriverDelegate {
  struct Configuration: Equatable {
    static let placeholderPublicKey = "paste_public_key_from_generate_keys"

    let feedURL: String
    let publicKey: String
    let isUsable: Bool

    var parsedFeedURL: URL? {
      URL(string: feedURL)
    }

    static func resolve(infoDictionary: [String: Any]?) -> Configuration {
      let feedURL = infoString(for: "SUFeedURL", in: infoDictionary)
      let publicKey = infoString(for: "SUPublicEDKey", in: infoDictionary)
      let parsedFeedURL = URL(string: feedURL)
      let hasValidFeedURL =
        parsedFeedURL?.scheme == "https"
        && parsedFeedURL?.host?.isEmpty == false
        && !feedURL.contains("$(")
      let hasPublicKey =
        !publicKey.isEmpty
        && !publicKey.contains("$(")
        && publicKey != placeholderPublicKey

      return Configuration(
        feedURL: feedURL,
        publicKey: publicKey,
        isUsable: hasValidFeedURL && hasPublicKey
      )
    }

    private static func infoString(for key: String, in infoDictionary: [String: Any]?) -> String {
      (infoDictionary?[key] as? String)?
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
  }

  private let logger = Logger(label: Constants.loggerLabel("service.software-update"))
  private var updaterController: SPUStandardUpdaterController?
  let configuration: Configuration

  @Published var automaticallyChecksForUpdates: Bool {
    didSet {
      guard let updater = updaterController?.updater,
        updater.automaticallyChecksForUpdates != automaticallyChecksForUpdates
      else {
        return
      }
      updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates
    }
  }

  var isConfigured: Bool {
    updaterController != nil
  }

  var feedURL: URL? {
    configuration.isUsable ? configuration.parsedFeedURL : nil
  }

  init(
    infoDictionary: [String: Any]? = Bundle.main.infoDictionary,
    startUpdater: Bool = true
  ) {
    let resolved = Configuration.resolve(infoDictionary: infoDictionary)
    self.configuration = resolved
    self.automaticallyChecksForUpdates = false
    super.init()

    guard resolved.isUsable else {
      logger.warning("Sparkle updater is disabled because SUFeedURL or SUPublicEDKey is missing")
      return
    }

    guard startUpdater else {
      return
    }

    let controller = SPUStandardUpdaterController(
      startingUpdater: true,
      updaterDelegate: nil,
      userDriverDelegate: self
    )
    self.updaterController = controller
    self.automaticallyChecksForUpdates = controller.updater.automaticallyChecksForUpdates
    logger.info("Sparkle updater started with feed \(resolved.feedURL)")
  }

  func checkForUpdates() {
    guard let updaterController else {
      logger.warning("Manual update check ignored because Sparkle is not configured")
      showAlert(
        title: L10n.shared["software_update.unavailable_title"],
        message: L10n.shared["software_update.unavailable_message"],
        style: .warning
      )
      return
    }

    NSApp.activate(ignoringOtherApps: true)
    updaterController.checkForUpdates(nil)
  }

  func standardUserDriverWillShowModalAlert() {
    NSApp.activate(ignoringOtherApps: true)
  }

  private func showAlert(title: String, message: String, style: NSAlert.Style) {
    Task { @MainActor in
      NSApp.activate(ignoringOtherApps: true)

      let alert = NSAlert()
      alert.alertStyle = style
      alert.messageText = title
      alert.informativeText = message
      alert.addButton(withTitle: L10n.shared["general.ok"])

      alert.runModal()
    }
  }
}
