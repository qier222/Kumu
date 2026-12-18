import Dispatch
import Foundation
import Logging

@MainActor
final class MemoryCacheCoordinator {
  static let shared = MemoryCacheCoordinator()

  private let logger = Logger(label: Constants.loggerLabel("memory-cache-coordinator"))
  private var memoryPressureSource: DispatchSourceMemoryPressure?
  private var hiddenNotificationObserver: NSObjectProtocol?
  private var scheduledPurgeTask: Task<Void, Never>?
  private var isStarted = false
  private let panelHidePurgeDelay: Duration = .seconds(15)

  private init() {}

  func start() {
    guard !isStarted else { return }
    isStarted = true

    let source = DispatchSource.makeMemoryPressureSource(
      eventMask: [.warning, .critical],
      queue: .main
    )
    source.setEventHandler { [weak self] in
      Task { @MainActor [weak self] in
        guard let self else { return }
        self.logger.warning("⚠️ 检测到系统内存压力，立即清理临时渲染缓存")
        self.purgeEphemeralCaches()
      }
    }
    source.resume()
    memoryPressureSource = source

    hiddenNotificationObserver = NotificationCenter.default.addObserver(
      forName: Notifications.MainWindowHidden.name,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        self?.schedulePurgeAfterPanelHide()
      }
    }
  }

  func stop() {
    scheduledPurgeTask?.cancel()
    scheduledPurgeTask = nil
    memoryPressureSource?.cancel()
    memoryPressureSource = nil
    if let observer = hiddenNotificationObserver {
      NotificationCenter.default.removeObserver(observer)
      hiddenNotificationObserver = nil
    }
    isStarted = false
  }

  func notifyMainWindowShown() {
    scheduledPurgeTask?.cancel()
    scheduledPurgeTask = nil
  }

  func purgeEphemeralCaches() {
    scheduledPurgeTask?.cancel()
    scheduledPurgeTask = nil
    ImageRenderCache.shared.clearCache()
    AppKitClipRecordCardSnapshotCache.shared.clearCache()
    RichTextCardPayloadResolver.clearCache()
    VideoThumbnailCache.clearCache()
    FileIconProvider.clearCache()
  }

  private func schedulePurgeAfterPanelHide() {
    scheduledPurgeTask?.cancel()
    let delay = panelHidePurgeDelay
    scheduledPurgeTask = Task { @MainActor [weak self] in
      do {
        try await Task.sleep(for: delay, tolerance: .seconds(2))
      } catch {
        return
      }
      guard let self, !Task.isCancelled else { return }
      self.logger.debug("🧹 主面板已隐藏超过宽限期，清理临时渲染缓存以降低驻留内存")
      self.purgeEphemeralCaches()
    }
  }
}
