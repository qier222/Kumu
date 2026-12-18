import Defaults
import Foundation

final class HistoryCleanupService {
  private static let nanosecondsPerSecond: UInt64 = 1_000_000_000
  private static let defaultCleanupInterval: UInt64 = 24 * 60 * 60 * 1_000_000_000

  private let clipRecordStorageService: ClipRecordStorageService
  private let cleanupInterval: UInt64
  private var cleanupTask: Task<Void, Never>?

  init(
    clipRecordStorageService: ClipRecordStorageService,
    cleanupInterval: UInt64 = HistoryCleanupService.defaultCleanupInterval
  ) {
    self.clipRecordStorageService = clipRecordStorageService
    self.cleanupInterval = cleanupInterval
  }

  deinit {
    stop()
  }

  func stop() {
    cleanupTask?.cancel()
    cleanupTask = nil
  }

  func start() {
    guard cleanupTask == nil else { return }

    cleanupTask = Task { [clipRecordStorageService, cleanupInterval] in
      while !Task.isCancelled {
        let sleepDuration = await Self.cleanupIfNeeded(
          using: clipRecordStorageService,
          cleanupInterval: cleanupInterval
        )

        do {
          try await Task.sleep(nanoseconds: sleepDuration)
        } catch {
          return
        }
      }
    }
  }

  private static func cleanupIfNeeded(
    using clipRecordStorageService: ClipRecordStorageService,
    cleanupInterval: UInt64
  ) async -> UInt64 {
    let now = Date()
    let cleanupIntervalInSeconds = TimeInterval(cleanupInterval) / TimeInterval(nanosecondsPerSecond)

    if let lastCleanupAt = Defaults[.lastHistoryCleanupAt] {
      let elapsed = now.timeIntervalSince(lastCleanupAt)
      if elapsed < cleanupIntervalInSeconds {
        return max(
          nanosecondsPerSecond,
          UInt64((cleanupIntervalInSeconds - elapsed) * TimeInterval(nanosecondsPerSecond))
        )
      }
    }

    await cleanupOnce(using: clipRecordStorageService)
    Defaults[.lastHistoryCleanupAt] = now
    return cleanupInterval
  }

  private static func cleanupOnce(using clipRecordStorageService: ClipRecordStorageService) async {
    guard let cutoffDate = Defaults[.historyRetentionDuration].cutoffDate() else {
      return
    }

    await clipRecordStorageService.eraseHistory(before: cutoffDate)
  }
}
