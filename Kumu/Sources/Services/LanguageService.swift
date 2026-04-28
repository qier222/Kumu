import Foundation
import Logging

final class LanguageService {
  private let logger = Logger(label: Constants.loggerLabel("language"))

  enum Language: String, CaseIterable, Identifiable {
    case system = "system"
    case english = "en"
    case chinese = "zh"

    var id: String { rawValue }

    var displayName: String {
      switch self {
      case .system:
        return L10n.shared["system_language"]
      case .english:
        return "English"
      case .chinese:
        return "中文"
      }
    }
  }

  var currentLanguage: Language {
    get {
      Language(rawValue: L10n.shared.language) ?? .system
    }
    set {
      L10n.shared.language = newValue.rawValue
      logger.info("🌐 Language changed to: \(newValue.displayName)")
    }
  }

  init() {
    logger.info("🌐 Language service initialized with: \(currentLanguage.displayName)")
  }

  func getCurrentLanguageCode() -> String {
    L10n.shared.effectiveLanguage
  }
}
