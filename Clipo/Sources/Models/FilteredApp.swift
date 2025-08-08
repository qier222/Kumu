//
//  FilteredApp.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import Foundation
import SwiftData

@Model
final class FilteredApp {
  @Attribute(.unique) var bundleId: String
  var name: String
  var iconData: Data?
  var isEnabled: Bool
  var createdAt: Date

  init(bundleId: String, name: String, iconData: Data? = nil, isEnabled: Bool = true) {
    self.bundleId = bundleId
    self.name = name
    self.iconData = iconData
    self.isEnabled = isEnabled
    self.createdAt = .now
  }
}

// MARK: - 预定义的常用过滤应用
extension FilteredApp {
  static let defaultFilteredApps: [FilteredAppData] = [
    FilteredAppData(bundleId: "com.1password.1password", name: "1Password"),
    FilteredAppData(bundleId: "com.apple.Passwords", name: "密码"),
  ]
}

// 用于创建 FilteredApp 的数据结构
struct FilteredAppData {
  let bundleId: String
  let name: String
}
