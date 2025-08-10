import Foundation
import SwiftUI

enum Preferences {
  static let launchAtLogin = PreferencesKey<Bool>("launchAtLogin", defaultValue: false)
  static let showInMenuBar = PreferencesKey<Bool>("showInMenuBar", defaultValue: true)
  static let playSound = PreferencesKey<Bool>("playSound", defaultValue: true)
  static let panelDockEdge = PreferencesKey<PanelDockEdge>(
    "panelDockEdge", defaultValue: .left)
}

enum PanelDockEdge: String, Codable {
  case top
  case bottom
  case left
  case right
}

struct PreferencesKey<Value> {
  let rawValue: String
  let defaultValue: Value

  init(_ rawValue: String, defaultValue: Value) {
    self.rawValue = rawValue
    self.defaultValue = defaultValue
    UserDefaults.standard.register(defaults: [rawValue: defaultValue])
  }
}

extension UserDefaults {
  func value<T>(for key: PreferencesKey<T>) -> T {
    object(forKey: key.rawValue) as? T ?? key.defaultValue
  }

  func set<T>(_ value: T, for key: PreferencesKey<T>) {
    set(value, forKey: key.rawValue)
  }
}

extension AppStorage where Value == Bool {
  init(_ key: PreferencesKey<Bool>, store: UserDefaults? = nil) {
    self.init(wrappedValue: key.defaultValue, key.rawValue, store: store)
  }
}

extension AppStorage where Value == String {
  init(_ key: PreferencesKey<String>, store: UserDefaults? = nil) {
    self.init(wrappedValue: key.defaultValue, key.rawValue, store: store)
  }
}

extension AppStorage where Value == Int {
  init(_ key: PreferencesKey<Int>, store: UserDefaults? = nil) {
    self.init(wrappedValue: key.defaultValue, key.rawValue, store: store)
  }
}

extension AppStorage where Value == Double {
  init(_ key: PreferencesKey<Double>, store: UserDefaults? = nil) {
    self.init(wrappedValue: key.defaultValue, key.rawValue, store: store)
  }
}

extension AppStorage where Value == Data {
  init(_ key: PreferencesKey<Data>, store: UserDefaults? = nil) {
    self.init(wrappedValue: key.defaultValue, key.rawValue, store: store)
  }
}
