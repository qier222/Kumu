import Foundation
import Logging
import Observation

@Observable
class AppFilterService {
  private let logger = Logger(label: "com.getclipo.app-filter")

  var filteredApps: [FilteredApp] = []

  init() {
    loadFilteredApps()
  }

  func shouldFilterApp(bundleId: String?) -> Bool {
    guard let bundleId = bundleId else {
      return false
    }

    return filteredApps.contains { app in
      app.bundleId == bundleId
    }
  }

  func loadFilteredApps() {
    let loaded = PreferencesJSON.load(Preferences.filteredApps, as: [FilteredApp].self) ?? []
    filteredApps = loaded.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
    logger.info("📋 已加载 \(filteredApps.count) 个过滤应用")
  }

  private func saveFilteredApps() {
    PreferencesJSON.save(filteredApps, to: Preferences.filteredApps)
    logger.info("💾 已保存过滤应用列表，共 \(filteredApps.count) 个")
  }

  func addFilteredApp(bundleId: String, name: String) {
    // 检查是否已存在
    if filteredApps.contains(where: { $0.bundleId == bundleId }) {
      logger.warning("⚠️ 应用 \(name) (\(bundleId)) 已在过滤列表中")
      return
    }

    let newApp = FilteredApp(bundleId: bundleId, name: name)
    filteredApps.append(newApp)
    filteredApps.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    saveFilteredApps()
    logger.info("✅ 已添加过滤应用: \(name) (\(bundleId))")
  }

  func removeFilteredApp(_ app: FilteredApp) {
    let originalCount = filteredApps.count
    filteredApps.removeAll { $0.bundleId == app.bundleId }
    if filteredApps.count != originalCount {
      saveFilteredApps()
      logger.info("✅ 已移除过滤应用: \(app.name)")
    } else {
      logger.warning("⚠️ 找不到要移除的应用: \(app.name) (\(app.bundleId))")
    }
  }

}
