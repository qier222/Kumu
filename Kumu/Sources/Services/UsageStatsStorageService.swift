import AppKit
import Foundation
import Logging
import SwiftData

struct UsageStatsSummary: Sendable {
  let firstRecordedAt: Date?
  let copyCount: Int
  let copySourceAppsTop10: [UsageAppStat]
  let copyTypeDistribution: [UsageContentTypeStat]
  let pasteCount: Int
  let pasteTargetAppsTop10: [UsageAppStat]
  let windowOpenCount: Int
  let activeDaysCount: Int
  let hourlyActivity: [UsageHourStat]
  let searchCount: Int
  let peakActivityDay: UsagePeakDay?
}

struct UsageAppStat: Sendable {
  let appName: String
  let bundleId: String?
  let count: Int
}

struct UsageContentTypeStat: Sendable {
  let contentType: ClipRecordType
  let count: Int
}

struct UsageHourStat: Sendable {
  let hour: Int
  let count: Int
}

struct UsagePeakDay: Sendable {
  let dayKey: String
  let count: Int
}

struct UsageAppTarget: Sendable {
  let name: String?
  let bundleId: String?

  init(app: NSRunningApplication?) {
    self.name = app?.localizedName
    self.bundleId = app?.bundleIdentifier
  }

  init(name: String?, bundleId: String?) {
    self.name = name
    self.bundleId = bundleId
  }
}

actor UsageStatsStorageService {
  private let modelContainer: ModelContainer
  private let logger = Logger(label: Constants.loggerLabel("usage-stats-storage-service"))

  init(modelContainer: ModelContainer) {
    self.modelContainer = modelContainer
  }

  func recordCopy(source: ClipRecordSource, contentType: ClipRecordType, recordID: UUID? = nil) async {
    await insert(
      UsageEvent(
        type: .copy,
        recordID: recordID,
        contentType: contentType,
        sourceApp: source.name,
        sourceAppBundleId: source.bundleId
      )
    )
  }

  func recordPaste(target: UsageAppTarget, contentType: ClipRecordType, recordID: UUID? = nil) async {
    await insert(
      UsageEvent(
        type: .paste,
        recordID: recordID,
        contentType: contentType,
        targetApp: target.name,
        targetAppBundleId: target.bundleId
      )
    )
  }

  func recordWindowOpen() async {
    await insert(UsageEvent(type: .windowOpen))
  }

  func recordSearch() async {
    await insert(UsageEvent(type: .search))
  }

  func annualSummary(for year: Int = Calendar.autoupdatingCurrent.component(.year, from: .now))
    async throws -> UsageStatsSummary
  {
    let events = try fetchEvents(for: year)
    return makeSummary(from: events)
  }

  func cumulativeSummary() async throws -> UsageStatsSummary {
    let events = try fetchAllEvents()
    return makeSummary(from: events)
  }

  private func makeSummary(from events: [UsageEvent]) -> UsageStatsSummary {
    var firstRecordedAt: Date?
    var copyCount = 0
    var pasteCount = 0
    var windowOpenCount = 0
    var searchCount = 0
    var activeDays = Set<String>()
    var hourlyCounts = Array(repeating: 0, count: 24)
    var copyApps: [String: UsageAppStat] = [:]
    var pasteApps: [String: UsageAppStat] = [:]
    var copyTypeCounts: [ClipRecordType: Int] = [:]
    var peakDayCounts: [String: Int] = [:]

    for event in events {
      if let earliest = firstRecordedAt {
        if event.timestamp < earliest {
          firstRecordedAt = event.timestamp
        }
      } else {
        firstRecordedAt = event.timestamp
      }

      activeDays.insert(event.dayKey)
      if (0..<24).contains(event.hour) {
        hourlyCounts[event.hour] += 1
      }

      switch event.type {
      case .copy:
        copyCount += 1
        accumulateAppStat(
          into: &copyApps,
          rawName: event.sourceApp,
          rawBundleId: event.sourceAppBundleId
        )
        if let contentType = event.contentType {
          copyTypeCounts[contentType, default: 0] += 1
        }
        peakDayCounts[event.dayKey, default: 0] += 1
      case .paste:
        pasteCount += 1
        accumulateAppStat(
          into: &pasteApps,
          rawName: event.targetApp,
          rawBundleId: event.targetAppBundleId
        )
        peakDayCounts[event.dayKey, default: 0] += 1
      case .windowOpen:
        windowOpenCount += 1
      case .search:
        searchCount += 1
      }
    }

    let copySourceAppsTop10 = sortedTop10Apps(from: copyApps)
    let pasteTargetAppsTop10 = sortedTop10Apps(from: pasteApps)
    let copyTypeDistribution = copyTypeCounts
      .map { UsageContentTypeStat(contentType: $0.key, count: $0.value) }
      .sorted {
        if $0.count != $1.count {
          return $0.count > $1.count
        }
        return $0.contentType.rawValue < $1.contentType.rawValue
      }
    let hourlyActivity = hourlyCounts.enumerated().map {
      UsageHourStat(hour: $0.offset, count: $0.element)
    }
    let peakActivityDay = peakDayCounts
      .map { UsagePeakDay(dayKey: $0.key, count: $0.value) }
      .min {
        if $0.count != $1.count {
          return $0.count > $1.count
        }
        return $0.dayKey < $1.dayKey
      }

    return UsageStatsSummary(
      firstRecordedAt: firstRecordedAt,
      copyCount: copyCount,
      copySourceAppsTop10: copySourceAppsTop10,
      copyTypeDistribution: copyTypeDistribution,
      pasteCount: pasteCount,
      pasteTargetAppsTop10: pasteTargetAppsTop10,
      windowOpenCount: windowOpenCount,
      activeDaysCount: activeDays.count,
      hourlyActivity: hourlyActivity,
      searchCount: searchCount,
      peakActivityDay: peakActivityDay
    )
  }

  private func insert(_ event: UsageEvent) async {
    do {
      let modelContext = ModelContext(modelContainer)
      try modelContext.transaction {
        modelContext.insert(event)
      }
    } catch {
      logger.error("❌ 记录统计事件失败: \(error)")
    }
  }

  private func fetchEvents(for year: Int) throws -> [UsageEvent] {
    let modelContext = ModelContext(modelContainer)
    let descriptor = FetchDescriptor<UsageEvent>(
      predicate: #Predicate { $0.year == year }
    )
    return try modelContext.fetch(descriptor)
  }

  private func fetchAllEvents() throws -> [UsageEvent] {
    let modelContext = ModelContext(modelContainer)
    let descriptor = FetchDescriptor<UsageEvent>()
    return try modelContext.fetch(descriptor)
  }

  private func accumulateAppStat(
    into aggregates: inout [String: UsageAppStat],
    rawName: String?,
    rawBundleId: String?
  ) {
    let trimmedName = rawName?.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedBundleId = rawBundleId?.trimmingCharacters(in: .whitespacesAndNewlines)
    let normalizedName =
      if let trimmedName, !trimmedName.isEmpty {
        trimmedName
      } else if let trimmedBundleId, !trimmedBundleId.isEmpty {
        trimmedBundleId
      } else {
        "Unknown"
      }
    let key =
      if let trimmedBundleId, !trimmedBundleId.isEmpty {
        "bundle:\(trimmedBundleId)"
      } else {
        "name:\(normalizedName)"
      }

    if let current = aggregates[key] {
      aggregates[key] = UsageAppStat(
        appName: current.appName,
        bundleId: current.bundleId,
        count: current.count + 1
      )
    } else {
      aggregates[key] = UsageAppStat(
        appName: normalizedName,
        bundleId: trimmedBundleId?.isEmpty == false ? trimmedBundleId : nil,
        count: 1
      )
    }
  }

  private func sortedTop10Apps(from aggregates: [String: UsageAppStat]) -> [UsageAppStat] {
    aggregates.values
      .sorted {
        if $0.count != $1.count {
          return $0.count > $1.count
        }
        return $0.appName.localizedStandardCompare($1.appName) == .orderedAscending
      }
      .prefix(10)
      .map { $0 }
  }
}
