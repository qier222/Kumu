import Defaults
import Foundation
import Logging
import Observation

final class LanguageService {
  private let logger = Logger(label: Constants.loggerLabel("language"))

  enum Language: String, CaseIterable, Identifiable {
    case auto = "auto"
    case english = "en"
    case chinese = "zh-Hans"

    var id: String { rawValue }

    var displayName: String {
      switch self {
      case .auto:
        return "Auto"
      case .english:
        return "English"
      case .chinese:
        return "中文"
      }
    }
  }

  var currentLanguage: Language {
    get {
      Language(rawValue: Defaults[.appLanguage]) ?? .auto
    }
    set {
      Defaults[.appLanguage] = newValue.rawValue
      applyLanguage(newValue)
      logger.info("🌐 Language changed to: \(newValue.displayName)")
    }
  }

  init() {
    applyLanguage(currentLanguage)
    logger.info("🌐 Language service initialized with: \(currentLanguage.displayName)")
  }

  private func applyLanguage(_ language: Language) {
    let locale: Locale

    switch language {
    case .auto:
      // Use system language
      locale = Locale.current
    case .english:
      locale = Locale(identifier: "en")
    case .chinese:
      locale = Locale(identifier: "zh-Hans")
    }

    // Set the locale for the current process
    switch language {
    case .auto:
      // Remove override to let system language take effect
      UserDefaults.standard.removeObject(forKey: "AppleLanguages")
      UserDefaults.standard.synchronize()
    case .english, .chinese:
      UserDefaults.standard.set([locale.identifier], forKey: "AppleLanguages")
      UserDefaults.standard.synchronize()
    }

    logger.info("🌐 Applied language: \(language.displayName) (locale: \(locale.identifier))")
  }

  func getCurrentLanguageCode() -> String {
    switch currentLanguage {
    case .auto:
      return Locale.current.language.languageCode?.identifier ?? "en"
    case .english:
      return "en"
    case .chinese:
      return "zh-Hans"
    }
  }
}
