import Foundation
import Logging

final class LanguageService {
  private let logger = Logger(label: Constants.loggerLabel("language"))

  enum Language: String, CaseIterable, Identifiable {
    case system = "system"
    case chinese = "zh"
    case traditionalChinese = "zh-Hant"
    case english = "en"
    case japanese = "ja"
    case korean = "ko"
    case french = "fr"
    case german = "de"
    case spanish = "es"
    case russian = "ru"
    case portuguese = "pt"
    case indonesian = "id"
    case italian = "it"
    case turkish = "tr"
    case vietnamese = "vi"
    case thai = "th"
    case polish = "pl"
    case dutch = "nl"

    var id: String { rawValue }

    var displayName: String {
      switch self {
      case .system:
        return L10n.shared["system_language"]
      case .chinese:
        return "简体中文"
      case .traditionalChinese:
        return "繁體中文"
      case .english:
        return "English"
      case .japanese:
        return "日本語"
      case .korean:
        return "한국어"
      case .french:
        return "Français"
      case .german:
        return "Deutsch"
      case .spanish:
        return "Español"
      case .russian:
        return "Русский"
      case .portuguese:
        return "Português"
      case .indonesian:
        return "Bahasa Indonesia"
      case .italian:
        return "Italiano"
      case .turkish:
        return "Türkçe"
      case .vietnamese:
        return "Tiếng Việt"
      case .thai:
        return "ไทย"
      case .polish:
        return "Polski"
      case .dutch:
        return "Nederlands"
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
