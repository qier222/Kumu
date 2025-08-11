import Foundation
import SwiftUI

enum Preferences {
  static let launchAtLogin = PreferencesKey<Bool>("launchAtLogin", defaultValue: false)
  static let showInMenuBar = PreferencesKey<Bool>("showInMenuBar", defaultValue: true)
  static let playSound = PreferencesKey<Bool>("playSound", defaultValue: true)
  static let panelDockEdge = PreferencesKey<PanelDockEdge>(
    "panelDockEdge", defaultValue: .left)
}

enum PanelDockEdge: String, Codable, Hashable {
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

// 为 RawRepresentable(String) 的类型（例如枚举）提供专门初始化，注册其 rawValue
extension PreferencesKey where Value: RawRepresentable, Value.RawValue == String {
  init(_ rawValue: String, defaultValue: Value) {
    self.rawValue = rawValue
    self.defaultValue = defaultValue
    UserDefaults.standard.register(defaults: [rawValue: defaultValue.rawValue])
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

// 为 RawRepresentable(String) 的类型提供取值与存值的泛型特化，使用 rawValue 与字符串互转
extension UserDefaults {
  func value<T>(for key: PreferencesKey<T>) -> T where T: RawRepresentable, T.RawValue == String {
    if let raw = string(forKey: key.rawValue), let converted = T(rawValue: raw) {
      return converted
    }
    return key.defaultValue
  }

  func set<T>(_ value: T, for key: PreferencesKey<T>)
  where T: RawRepresentable, T.RawValue == String {
    set(value.rawValue, forKey: key.rawValue)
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

extension AppStorage where Value: RawRepresentable, Value.RawValue == String {
  init(_ key: PreferencesKey<Value>, store: UserDefaults? = nil) {
    self.init(wrappedValue: key.defaultValue, key.rawValue, store: store)
  }
}
