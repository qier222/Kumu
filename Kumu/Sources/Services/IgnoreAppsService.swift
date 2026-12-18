import Defaults
import Foundation
import Logging
import Observation

@Observable
class IgnoreAppsService {
  private let logger = Logger(label: Constants.loggerLabel("ignore-apps-service"))

  var ignoreApps: [IgnoreApp] = []

  init() {
    loadIgnoreApps()
  }

  func shouldIgnoreApp(bundleId: String?) -> Bool {
    guard let bundleId = bundleId else {
      return false
    }

    return ignoreApps.contains { app in
      app.bundleId == bundleId
    }
  }

  func loadIgnoreApps() {
    let loaded = Defaults[.ignoreApps]
    ignoreApps = loaded.sorted {
      $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
    }
    logger.info("📋 已加载 \(ignoreApps.count) 个过滤应用")
  }

  private func saveIgnoreApps() {
    Defaults[.ignoreApps] = ignoreApps
    logger.info("💾 已保存过滤应用列表，共 \(ignoreApps.count) 个")
  }

  func addIgnoreApp(bundleId: String, name: String) {
    // 检查是否已存在
    if ignoreApps.contains(where: { $0.bundleId == bundleId }) {
      logger.warning("⚠️ 应用 \(name) (\(bundleId)) 已在过滤列表中")
      return
    }

    let newApp = IgnoreApp(bundleId: bundleId, name: name)
    ignoreApps.append(newApp)
    ignoreApps.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    saveIgnoreApps()
    logger.info("✅ 已添加过滤应用: \(name) (\(bundleId))")
  }

  func removeIgnoreApp(_ app: IgnoreApp) {
    let originalCount = ignoreApps.count
    ignoreApps.removeAll { $0.bundleId == app.bundleId }
    if ignoreApps.count != originalCount {
      saveIgnoreApps()
      logger.info("✅ 已移除过滤应用: \(app.name)")
    } else {
      logger.warning("⚠️ 找不到要移除的应用: \(app.name) (\(app.bundleId))")
    }
  }

}
