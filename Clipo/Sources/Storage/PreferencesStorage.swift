import Foundation
import SwiftUI

enum Preferences {
  static let launchAtLogin = PreferencesKey<Bool>(
    "launchAtLogin", defaultValue: PreferencesDefaults.launchAtLogin)
  static let showInMenuBar = PreferencesKey<Bool>(
    "showInMenuBar", defaultValue: PreferencesDefaults.showInMenuBar)
  static let playSound = PreferencesKey<Bool>(
    "playSound", defaultValue: PreferencesDefaults.playSound)
  static let panelDockEdge = PreferencesKey<PanelDockEdge>(
    "panelDockEdge", defaultValue: PreferencesDefaults.panelDockEdge)
  static let filteredApps: PreferencesKey<Data> = {
    let defaults: [FilteredApp] = PreferencesDefaults.filteredApps
    let data = (try? JSONEncoder().encode(defaults)) ?? Data()
    return PreferencesKey<Data>("filteredApps", defaultValue: data)
  }()
}

struct PreferencesDefaults {
  static let launchAtLogin = false
  static let showInMenuBar = true
  static let playSound = true
  static let panelDockEdge: PanelDockEdge = .left
  static let filteredApps: [FilteredApp] = [
    FilteredApp(bundleId: "com.1password.1password", name: "1Password"),
    FilteredApp(bundleId: "com.apple.Passwords", name: "密码"),
  ]
}

enum PanelDockEdge: String, Codable, Hashable {
  case top
  case bottom
  case left
  case right
}

struct FilteredApp: Codable, Hashable {
  let bundleId: String
  var name: String
}

// 下面的是 UserDefaults 的封装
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
    if let raw = string(forKey: key.rawValue), let converted = T(rawValue: raw) { return converted }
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

enum PreferencesJSON {
  static func load<T: Decodable>(_ key: PreferencesKey<Data>, as type: T.Type) -> T? {
    guard let data = UserDefaults.standard.data(forKey: key.rawValue), !data.isEmpty else {
      return nil
    }
    do { return try JSONDecoder().decode(T.self, from: data) } catch { return nil }
  }

  static func save<T: Encodable>(_ value: T, to key: PreferencesKey<Data>) {
    do {
      let data = try JSONEncoder().encode(value)
      UserDefaults.standard.set(data, forKey: key.rawValue)
    } catch {
      // 忽略写入错误
    }
  }
}

// UserDefaults 浏览与维护封装（仅在本文件中直接访问 UserDefaults）
struct PreferencesInspector {
  static func appBundleIdentifier() -> String {
    Bundle.main.bundleIdentifier ?? ""
  }

  static func currentDomain() -> [String: Any] {
    let bundleId = appBundleIdentifier()
    return UserDefaults.standard.persistentDomain(forName: bundleId) ?? [:]
  }

  static func clearAll() {
    if let bundleId = Bundle.main.bundleIdentifier {
      UserDefaults.standard.removePersistentDomain(forName: bundleId)
    }
  }
}
