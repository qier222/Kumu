//
//  AppFilterService.swift
//  Clipo
//
//  Created by Max on 2025/7/31.
//

import Foundation
import Logging
import SwiftData

@Observable
class AppFilterService {
  private let modelContext: ModelContext
  private let logger = Logger(label: "clipo.app-filter")

  var filteredApps: [FilteredApp] = []

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
    loadFilteredApps()
    initializeDefaultFilters()
  }

  // MARK: - 核心过滤功能

  /// 检查指定的 bundle ID 是否应该被过滤
  func shouldFilterApp(bundleId: String?) -> Bool {
    guard let bundleId = bundleId else {
      return false
    }

    if bundleId == "com.qier222.Clipo" {
      return true
    }

    return filteredApps.contains { app in
      app.bundleId == bundleId && app.isEnabled
    }
  }

  // MARK: - 过滤列表管理

  func loadFilteredApps() {
    do {
      let descriptor = FetchDescriptor<FilteredApp>(
        sortBy: [SortDescriptor(\.name)]
      )
      filteredApps = try modelContext.fetch(descriptor)
      logger.info("📋 已加载 \(filteredApps.count) 个过滤应用")
    } catch {
      logger.error("❌ 加载过滤应用失败: \(error)")
      filteredApps = []
    }
  }

  func addFilteredApp(bundleId: String, name: String, iconData: Data? = nil) {
    // 检查是否已存在
    if filteredApps.contains(where: { $0.bundleId == bundleId }) {
      logger.warning("⚠️ 应用 \(name) (\(bundleId)) 已在过滤列表中")
      return
    }

    do {
      try modelContext.transaction {
        let filteredApp = FilteredApp(
          bundleId: bundleId,
          name: name,
          iconData: iconData
        )
        modelContext.insert(filteredApp)
      }
      loadFilteredApps()
      logger.info("✅ 已添加过滤应用: \(name) (\(bundleId))")
    } catch {
      logger.error("❌ 添加过滤应用失败: \(error)")
    }
  }

  func removeFilteredApp(_ app: FilteredApp) {
    do {
      try modelContext.transaction {
        modelContext.delete(app)
      }
      loadFilteredApps()
      logger.info("✅ 已移除过滤应用: \(app.name)")
    } catch {
      logger.error("❌ 移除过滤应用失败: \(error)")
    }
  }

  func toggleAppFilter(_ app: FilteredApp) {
    do {
      try modelContext.transaction {
        app.isEnabled.toggle()
      }
      loadFilteredApps()
      logger.info("✅ 已\(app.isEnabled ? "启用" : "禁用")过滤应用: \(app.name)")
    } catch {
      logger.error("❌ 切换过滤应用状态失败: \(error)")
    }
  }

  // MARK: - 初始化默认过滤应用

  private func initializeDefaultFilters() {
    // 检查是否已经初始化过默认过滤应用
    let existingCount = filteredApps.count

    if existingCount == 0 {
      logger.info("🔄 初始化默认过滤应用...")

      for appData in FilteredApp.defaultFilteredApps {
        addFilteredApp(
          bundleId: appData.bundleId,
          name: appData.name
        )
      }

      logger.info("✅ 已初始化 \(FilteredApp.defaultFilteredApps.count) 个默认过滤应用")
    }
  }
}
