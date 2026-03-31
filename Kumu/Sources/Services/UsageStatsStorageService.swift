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
    let copyEvents = events.filter { $0.type == .copy }
    let pasteEvents = events.filter { $0.type == .paste }
    let windowOpenEvents = events.filter { $0.type == .windowOpen }
    let searchEvents = events.filter { $0.type == .search }

    return UsageStatsSummary(
      firstRecordedAt: events.map(\.timestamp).min(),
      copyCount: copyEvents.count,
      copySourceAppsTop10: topApps(from: copyEvents, appName: \.sourceApp, bundleId: \.sourceAppBundleId),
      copyTypeDistribution: contentTypeDistribution(from: copyEvents),
      pasteCount: pasteEvents.count,
      pasteTargetAppsTop10: topApps(from: pasteEvents, appName: \.targetApp, bundleId: \.targetAppBundleId),
      windowOpenCount: windowOpenEvents.count,
      activeDaysCount: Set(events.map(\.dayKey)).count,
      hourlyActivity: hourlyActivity(from: events),
      searchCount: searchEvents.count,
      peakActivityDay: peakDay(from: copyEvents + pasteEvents)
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

  private func topApps(
    from events: [UsageEvent],
    appName: KeyPath<UsageEvent, String?>,
    bundleId: KeyPath<UsageEvent, String?>
  ) -> [UsageAppStat] {
    var aggregates: [String: UsageAppStat] = [:]

    for event in events {
      let rawName = event[keyPath: appName]?.trimmingCharacters(in: .whitespacesAndNewlines)
      let rawBundleId = event[keyPath: bundleId]?.trimmingCharacters(in: .whitespacesAndNewlines)
      let normalizedName =
        if let rawName, !rawName.isEmpty {
          rawName
        } else if let rawBundleId, !rawBundleId.isEmpty {
          rawBundleId
        } else {
          "Unknown"
        }
      let key =
        if let rawBundleId, !rawBundleId.isEmpty {
          "bundle:\(rawBundleId)"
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
          bundleId: rawBundleId?.isEmpty == false ? rawBundleId : nil,
          count: 1
        )
      }
    }

    return aggregates.values
      .sorted {
        if $0.count != $1.count {
          return $0.count > $1.count
        }
        return $0.appName.localizedStandardCompare($1.appName) == .orderedAscending
      }
      .prefix(10)
      .map { $0 }
  }

  private func contentTypeDistribution(from events: [UsageEvent]) -> [UsageContentTypeStat] {
    var counts: [ClipRecordType: Int] = [:]

    for event in events {
      guard let contentType = event.contentType else { continue }
      counts[contentType, default: 0] += 1
    }

    return counts.map { UsageContentTypeStat(contentType: $0.key, count: $0.value) }
      .sorted {
        if $0.count != $1.count {
          return $0.count > $1.count
        }
        return $0.contentType.rawValue < $1.contentType.rawValue
      }
  }

  private func hourlyActivity(from events: [UsageEvent]) -> [UsageHourStat] {
    var counts = Array(repeating: 0, count: 24)

    for event in events where (0..<24).contains(event.hour) {
      counts[event.hour] += 1
    }

    return counts.enumerated().map { UsageHourStat(hour: $0.offset, count: $0.element) }
  }

  private func peakDay(from events: [UsageEvent]) -> UsagePeakDay? {
    guard !events.isEmpty else { return nil }

    var counts: [String: Int] = [:]
    for event in events {
      counts[event.dayKey, default: 0] += 1
    }

    return counts.map { UsagePeakDay(dayKey: $0.key, count: $0.value) }
      .sorted {
        if $0.count != $1.count {
          return $0.count > $1.count
        }
        return $0.dayKey < $1.dayKey
      }
      .first
  }
}
