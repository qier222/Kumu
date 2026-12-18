import AppKit
import SwiftData
import SwiftUI
import os

struct AppKitClipRecordListScrollCommand: Equatable {
  let id: UUID
  let target: AppKitClipRecordListScrollTarget
  let animated: Bool

  init(
    id: UUID = UUID(),
    target: AppKitClipRecordListScrollTarget,
    animated: Bool = true
  ) {
    self.id = id
    self.target = target
    self.animated = animated
  }
}

enum AppKitClipRecordListScrollTarget: Equatable {
  case top
  case bottom
  case record(UUID)
}

enum AppKitClipRecordListDragPolicy {
  static let minimumInitiationDistance: CGFloat = 6

  static func shouldBeginDrag(from startLocation: NSPoint?, to currentLocation: NSPoint) -> Bool {
    guard let startLocation else { return false }

    let horizontalDistance = currentLocation.x - startLocation.x
    let verticalDistance = currentLocation.y - startLocation.y
    let squaredDistance =
      horizontalDistance * horizontalDistance + verticalDistance * verticalDistance
    return squaredDistance >= minimumInitiationDistance * minimumInitiationDistance
  }
}

struct AppKitClipRecordListView: NSViewRepresentable {
  @Environment(AppState.self) private var appState
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.modelContext) private var modelContext

  let records: [ClipRecord]
  let isHorizontal: Bool
  let emptyMessage: String?
  let showsBackToTopButton: Bool
  let backToTopTitle: String
  let localizationIdentifier: String
  let scrollCommand: AppKitClipRecordListScrollCommand?
  let selectedClipRecordID: UUID?
  let detailPopoverClipRecordID: UUID?
  let actionsPopoverClipRecordID: UUID?
  let onBackToTop: () -> Void
  let onNearEnd: () -> Void
  let onDelete: (ClipRecord) -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(onDelete: onDelete, onBackToTop: onBackToTop, onNearEnd: onNearEnd)
  }

  func makeNSView(context: Context) -> AppKitClipRecordListContainerView {
    context.coordinator.updateEnvironment(
      appState: appState,
      modelContext: modelContext,
      colorScheme: colorScheme
    )

    let view = AppKitClipRecordListContainerView()
    view.install(coordinator: context.coordinator)
    return view
  }

  func updateNSView(_ nsView: AppKitClipRecordListContainerView, context: Context) {
    context.coordinator.onDelete = onDelete
    context.coordinator.onBackToTop = onBackToTop
    context.coordinator.onNearEnd = onNearEnd
    context.coordinator.updateEnvironment(
      appState: appState,
      modelContext: modelContext,
      colorScheme: colorScheme
    )

    nsView.configure(
      records: records,
      isHorizontal: isHorizontal,
      emptyMessage: emptyMessage,
      showsBackToTopButton: showsBackToTopButton,
      backToTopTitle: backToTopTitle,
      localizationIdentifier: localizationIdentifier,
      selectedClipRecordID: selectedClipRecordID,
      detailPopoverClipRecordID: detailPopoverClipRecordID,
      actionsPopoverClipRecordID: actionsPopoverClipRecordID,
      colorScheme: colorScheme
    )
    nsView.performScrollCommandIfNeeded(scrollCommand)
  }

  final class Coordinator: NSObject, NSCollectionViewDelegateFlowLayout,
    NSCollectionViewPrefetching
  {
    private enum Section: Hashable {
      case main
    }

    var isHorizontal = false
    var showsBackToTopButton = false
    var backToTopTitle = ""
    var colorScheme: ColorScheme = .light
    var selectedClipRecordID: UUID?
    var detailPopoverClipRecordID: UUID?
    var actionsPopoverClipRecordID: UUID?
    var onDelete: (ClipRecord) -> Void
    var onBackToTop: () -> Void
    var onNearEnd: () -> Void

    private var appState: AppState?
    private var modelContext: ModelContext?
    private var dataSource: NSCollectionViewDiffableDataSource<Section, UUID>?
    private var recordsByID: [UUID: ClipRecord] = [:]
    private var isLiveScrolling = false
    private var lastNearEndRequestedCount = -1

    init(
      onDelete: @escaping (ClipRecord) -> Void,
      onBackToTop: @escaping () -> Void,
      onNearEnd: @escaping () -> Void
    ) {
      self.onDelete = onDelete
      self.onBackToTop = onBackToTop
      self.onNearEnd = onNearEnd
    }

    func installDataSource(on collectionView: NSCollectionView) {
      let dataSource = NSCollectionViewDiffableDataSource<Section, UUID>(
        collectionView: collectionView
      ) { [weak self] collectionView, indexPath, recordID in
        guard
          let self,
          let item = collectionView.makeItem(
            withIdentifier: AppKitClipRecordCollectionViewItem.identifier,
            for: indexPath
          ) as? AppKitClipRecordCollectionViewItem
        else {
          return nil
        }

        self.configure(item, recordID: recordID)
        return item
      }
      dataSource.supplementaryViewProvider = {
        [weak self]
        (
          collectionView: NSCollectionView,
          kind: NSCollectionView.SupplementaryElementKind,
          indexPath: IndexPath
        ) -> (NSView & NSCollectionViewElement)? in
        self?.supplementaryView(in: collectionView, kind: kind, indexPath: indexPath)
      }
      self.dataSource = dataSource
    }

    func updateEnvironment(
      appState: AppState,
      modelContext: ModelContext,
      colorScheme: ColorScheme
    ) {
      self.appState = appState
      self.modelContext = modelContext
      self.colorScheme = colorScheme
    }

    func updateRecords(_ records: [ClipRecord]) {
      let newRecordsByID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
      recordsByID = newRecordsByID
      if records.count != lastNearEndRequestedCount {
        lastNearEndRequestedCount = -1
      }
    }

    func notifyNearEndIfNeeded(representedCount: Int) {
      guard representedCount > 0, representedCount != lastNearEndRequestedCount else {
        return
      }
      lastNearEndRequestedCount = representedCount
      onNearEnd()
    }

    func applySnapshot(recordIDs: [UUID], completion: @escaping () -> Void) {
      guard let dataSource else {
        completion()
        return
      }

      let currentSnapshot = dataSource.snapshot()
      let hasExistingSnapshot = !currentSnapshot.sectionIdentifiers.isEmpty
      let existingIDs = hasExistingSnapshot ? currentSnapshot.itemIdentifiers(inSection: .main) : []
      let isPureAppend =
        hasExistingSnapshot
        && recordIDs.count > existingIDs.count
        && recordIDs.starts(with: existingIDs)
      var snapshot = NSDiffableDataSourceSnapshot<Section, UUID>()
      snapshot.appendSections([.main])
      snapshot.appendItems(recordIDs, toSection: .main)

      guard hasExistingSnapshot, !isPureAppend else {
        dataSource.apply(snapshot, animatingDifferences: false, completion: completion)
        return
      }

      NSAnimationContext.runAnimationGroup { context in
        context.duration = 0
        context.allowsImplicitAnimation = false
        dataSource.apply(snapshot, animatingDifferences: true, completion: completion)
      }
    }

    func recordID(at indexPath: IndexPath) -> UUID? {
      dataSource?.itemIdentifier(for: indexPath)
    }

    func setLiveScrolling(_ isLiveScrolling: Bool) {
      self.isLiveScrolling = isLiveScrolling
    }

    fileprivate func configure(
      _ item: AppKitClipRecordCollectionViewItem,
      recordID: UUID
    ) {
      guard
        let record = recordsByID[recordID],
        let appState,
        let modelContext
      else {
        item.prepareForReuse()
        return
      }

      item.configure(
        record: record,
        appState: appState,
        modelContext: modelContext,
        colorScheme: colorScheme,
        isLiveScrolling: isLiveScrolling,
        selectedClipRecordID: selectedClipRecordID,
        detailPopoverClipRecordID: detailPopoverClipRecordID,
        actionsPopoverClipRecordID: actionsPopoverClipRecordID,
        onDelete: { [weak self] record in
          self?.onDelete(record)
        }
      )
    }

    fileprivate func configure(_ footer: AppKitClipRecordListFooterView) {
      footer.configure(title: backToTopTitle) { [weak self] in
        self?.onBackToTop()
      }
    }

    private func supplementaryView(
      in collectionView: NSCollectionView,
      kind: NSCollectionView.SupplementaryElementKind,
      indexPath: IndexPath
    ) -> (NSView & NSCollectionViewElement)? {
      guard
        kind == NSCollectionView.elementKindSectionFooter,
        let footer = collectionView.makeSupplementaryView(
          ofKind: kind,
          withIdentifier: AppKitClipRecordListFooterView.identifier,
          for: indexPath
        ) as? AppKitClipRecordListFooterView
      else {
        return nil
      }

      configure(footer)
      return footer
    }

    func collectionView(
      _ collectionView: NSCollectionView,
      prefetchItemsAt indexPaths: [IndexPath]
    ) {
      guard
        !collectionView.inLiveResize,
        collectionView.enclosingScrollView?.inLiveResize != true
      else {
        return
      }

      // ClipRecord stays on MainActor. Only immutable image data / paths are captured here;
      // decoding runs on ImageRenderCache's bounded background prefetcher even during live scroll.
      for recordID in indexPaths.prefix(8).compactMap(recordID(at:)) {
        guard let record = recordsByID[recordID] else { continue }
        AppKitClipRecordCardSnapshotCache.shared.prefetchImages(for: record)
      }
    }

    func collectionView(
      _ collectionView: NSCollectionView,
      cancelPrefetchingForItemsAt indexPaths: [IndexPath]
    ) {
      for recordID in indexPaths.compactMap(recordID(at:)) {
        guard let record = recordsByID[recordID] else { continue }
        AppKitClipRecordCardSnapshotCache.shared.cancelPrefetchImages(for: record)
      }
    }

    func collectionView(
      _ collectionView: NSCollectionView,
      layout collectionViewLayout: NSCollectionViewLayout,
      sizeForItemAt indexPath: IndexPath
    ) -> NSSize {
      UISizes.CardSize
    }

    func collectionView(
      _ collectionView: NSCollectionView,
      layout collectionViewLayout: NSCollectionViewLayout,
      insetForSectionAt section: Int
    ) -> NSEdgeInsets {
      let topInset = isHorizontal ? 48 + UISizes.CardMargin : 48
      let bottomInset = showsBackToTopButton ? 0 : (isHorizontal ? UISizes.CardMargin : 1)
      return NSEdgeInsets(
        top: topInset,
        left: UISizes.CardMargin,
        bottom: bottomInset,
        right: UISizes.CardMargin
      )
    }

    func collectionView(
      _ collectionView: NSCollectionView,
      layout collectionViewLayout: NSCollectionViewLayout,
      minimumLineSpacingForSectionAt section: Int
    ) -> CGFloat {
      UISizes.CardMargin
    }

    func collectionView(
      _ collectionView: NSCollectionView,
      layout collectionViewLayout: NSCollectionViewLayout,
      minimumInteritemSpacingForSectionAt section: Int
    ) -> CGFloat {
      UISizes.CardMargin
    }

    func collectionView(
      _ collectionView: NSCollectionView,
      layout collectionViewLayout: NSCollectionViewLayout,
      referenceSizeForFooterInSection section: Int
    ) -> NSSize {
      guard showsBackToTopButton else {
        return .zero
      }

      let width =
        collectionView.bounds.width.isFinite && collectionView.bounds.width > 0
        ? collectionView.bounds.width
        : UISizes.CardSize.width + UISizes.CardMargin * 2
      return NSSize(width: width, height: 72)
    }
  }
}

private final class AppKitClipRecordListScrollView: NSScrollView {
  override var hasVerticalScroller: Bool {
    get { false }
    set { super.hasVerticalScroller = false }
  }

  override var hasHorizontalScroller: Bool {
    get { false }
    set { super.hasHorizontalScroller = false }
  }

  override var verticalScroller: NSScroller? {
    get { nil }
    set { super.verticalScroller = nil }
  }

  override var horizontalScroller: NSScroller? {
    get { nil }
    set { super.horizontalScroller = nil }
  }
}

final class AppKitClipRecordListContainerView: NSView {
  private static let performanceLog = OSLog(
    subsystem: Constants.bundleIdentifier,
    category: "main-window-list"
  )

  private let scrollView = AppKitClipRecordListScrollView()
  private let collectionView = NSCollectionView()
  private let flowLayout = NSCollectionViewFlowLayout()
  private let emptyLabel = NSTextField(labelWithString: "")

  private var representedRecordIDs: [UUID] = []
  private var representedRecordRevisions: [UUID: Int] = [:]
  private var hasAppliedSnapshot = false
  private var isHorizontal = false
  private var showsBackToTopButton = false
  private var backToTopTitle = ""
  private var localizationIdentifier = ""
  private var emptyMessage: String?
  private var selectedClipRecordID: UUID?
  private var detailPopoverClipRecordID: UUID?
  private var actionsPopoverClipRecordID: UUID?
  private var colorScheme: ColorScheme = .light
  private var lastScrollCommandID: UUID?
  private var pendingScrollCommand: AppKitClipRecordListScrollCommand?
  private var lastLayoutBoundsSize: NSSize = .zero
  private var needsCollectionGeometryUpdate = true
  private var isUpdatingCollectionGeometry = false
  private var isAwaitingSnapshotGeometryUpdate = false
  private var snapshotApplyGeneration = 0
  private var relativeDateRefreshTask: Task<Void, Never>?
  private weak var coordinator: AppKitClipRecordListView.Coordinator?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    configureViewHierarchy()
    scrollView.contentView.postsBoundsChangedNotifications = true
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(contentViewBoundsDidChange(_:)),
      name: NSView.boundsDidChangeNotification,
      object: scrollView.contentView
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(liveScrollDidStart(_:)),
      name: NSScrollView.willStartLiveScrollNotification,
      object: scrollView
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(liveScrollDidEnd(_:)),
      name: NSScrollView.didEndLiveScrollNotification,
      object: scrollView
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(mainWindowDidShow(_:)),
      name: Notifications.MainWindowShown.name,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(mainWindowDidHide(_:)),
      name: Notifications.MainWindowHidden.name,
      object: nil
    )
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  deinit {
    relativeDateRefreshTask?.cancel()
    NotificationCenter.default.removeObserver(self)
  }

  func install(coordinator: AppKitClipRecordListView.Coordinator) {
    self.coordinator = coordinator
    coordinator.installDataSource(on: collectionView)
    collectionView.delegate = coordinator
    collectionView.prefetchDataSource = coordinator
  }

  func configure(
    records: [ClipRecord],
    isHorizontal: Bool,
    emptyMessage: String?,
    showsBackToTopButton: Bool,
    backToTopTitle: String,
    localizationIdentifier: String,
    selectedClipRecordID: UUID?,
    detailPopoverClipRecordID: UUID?,
    actionsPopoverClipRecordID: UUID?,
    colorScheme: ColorScheme
  ) {
    let hadAppliedSnapshot = hasAppliedSnapshot
    let previousRecordCount = representedRecordIDs.count
    var recordIDs: [UUID] = []
    var changedRevisionValues: [UUID: Int] = [:]
    var recordIDsToRefresh = Set<UUID>()
    recordIDs.reserveCapacity(records.count)
    for record in records {
      recordIDs.append(record.id)
      let revision = record.renderRevision ?? 0
      if let previousRevision = representedRecordRevisions[record.id],
        previousRevision != revision
      {
        changedRevisionValues[record.id] = revision
        recordIDsToRefresh.insert(record.id)
      }
    }
    let needsSnapshotApply = !hasAppliedSnapshot || representedRecordIDs != recordIDs
    var recordRevisions = representedRecordRevisions
    if needsSnapshotApply {
      recordRevisions = Dictionary(
        uniqueKeysWithValues: records.map { ($0.id, $0.renderRevision ?? 0) }
      )
    } else {
      for (recordID, revision) in changedRevisionValues {
        recordRevisions[recordID] = revision
      }
    }
    let footerPresentationChanged =
      self.backToTopTitle != backToTopTitle
      || self.showsBackToTopButton != showsBackToTopButton
    let emptyMessageChanged = self.emptyMessage != emptyMessage
    let layoutChanged =
      self.isHorizontal != isHorizontal
      || self.showsBackToTopButton != showsBackToTopButton
    let refreshesEveryVisibleItem =
      hadAppliedSnapshot
      && (self.colorScheme != colorScheme
        || self.localizationIdentifier != localizationIdentifier)

    let recordsNeedCoordinatorUpdate =
      !hadAppliedSnapshot || needsSnapshotApply || !recordIDsToRefresh.isEmpty
    if hadAppliedSnapshot {
      recordIDsToRefresh.formUnion(
        changedRecordIDs(from: self.selectedClipRecordID, to: selectedClipRecordID)
      )
      recordIDsToRefresh.formUnion(
        changedRecordIDs(
          from: self.detailPopoverClipRecordID,
          to: detailPopoverClipRecordID
        )
      )
      recordIDsToRefresh.formUnion(
        changedRecordIDs(
          from: self.actionsPopoverClipRecordID,
          to: actionsPopoverClipRecordID
        )
      )
    }
    recordIDsToRefresh.formIntersection(recordIDs)

    representedRecordIDs = recordIDs
    representedRecordRevisions = recordRevisions
    self.isHorizontal = isHorizontal
    self.showsBackToTopButton = showsBackToTopButton
    self.backToTopTitle = backToTopTitle
    self.localizationIdentifier = localizationIdentifier
    self.emptyMessage = emptyMessage
    self.selectedClipRecordID = selectedClipRecordID
    self.detailPopoverClipRecordID = detailPopoverClipRecordID
    self.actionsPopoverClipRecordID = actionsPopoverClipRecordID
    self.colorScheme = colorScheme

    if recordsNeedCoordinatorUpdate {
      coordinator?.updateRecords(records)
    }
    coordinator?.isHorizontal = isHorizontal
    coordinator?.showsBackToTopButton = showsBackToTopButton
    coordinator?.backToTopTitle = backToTopTitle
    coordinator?.selectedClipRecordID = selectedClipRecordID
    coordinator?.detailPopoverClipRecordID = detailPopoverClipRecordID
    coordinator?.actionsPopoverClipRecordID = actionsPopoverClipRecordID
    coordinator?.colorScheme = colorScheme

    if emptyMessageChanged {
      updateEmptyMessage()
    }

    if needsSnapshotApply {
      flowLayout.invalidateLayout()
      snapshotApplyGeneration += 1
      let applyGeneration = snapshotApplyGeneration
      isAwaitingSnapshotGeometryUpdate = true
      let signpostID = OSSignpostID(log: Self.performanceLog)
      os_signpost(
        .begin,
        log: Self.performanceLog,
        name: "Apply List Snapshot",
        signpostID: signpostID,
        "old=%{public}d new=%{public}d",
        hasAppliedSnapshot ? previousRecordCount : 0,
        recordIDs.count
      )
      let snapshotCompletion = { [weak self] in
        os_signpost(
          .end,
          log: Self.performanceLog,
          name: "Apply List Snapshot",
          signpostID: signpostID
        )
        guard let self, self.snapshotApplyGeneration == applyGeneration else { return }
        self.isAwaitingSnapshotGeometryUpdate = false
        self.markCollectionGeometryNeedsUpdate()
        self.collectionView.layoutSubtreeIfNeeded()
        self.updateCollectionViewFrameIfNeeded(force: true)
        if let pendingScrollCommand = self.pendingScrollCommand {
          self.pendingScrollCommand = nil
          self.scheduleScrollCommand(pendingScrollCommand)
        }
      }
      if let coordinator {
        coordinator.applySnapshot(recordIDs: recordIDs, completion: snapshotCompletion)
      } else {
        snapshotCompletion()
      }
      hasAppliedSnapshot = true
    }

    if layoutChanged, !needsSnapshotApply {
      flowLayout.invalidateLayout()
      markCollectionGeometryNeedsUpdate()
    }

    if refreshesEveryVisibleItem {
      refreshVisibleItems(recordIDs: nil)
    } else if !recordIDsToRefresh.isEmpty {
      refreshVisibleItems(recordIDs: recordIDsToRefresh)
    }
    if footerPresentationChanged {
      refreshVisibleFooterIfNeeded()
    }
    if !needsSnapshotApply {
      updateCollectionViewFrameIfNeeded()
    }
  }

  func performScrollCommandIfNeeded(_ command: AppKitClipRecordListScrollCommand?) {
    guard let command, command.id != lastScrollCommandID else {
      return
    }

    lastScrollCommandID = command.id
    if isAwaitingSnapshotGeometryUpdate {
      pendingScrollCommand = command
      return
    }
    scheduleScrollCommand(command)
  }

  private func scheduleScrollCommand(_ command: AppKitClipRecordListScrollCommand) {
    Task { @MainActor [weak self] in
      await Task.yield()
      guard let self, self.lastScrollCommandID == command.id else { return }
      guard !self.isAwaitingSnapshotGeometryUpdate else {
        self.pendingScrollCommand = command
        return
      }
      self.markCollectionGeometryNeedsUpdate()
      self.layoutSubtreeIfNeeded()
      self.updateCollectionViewFrameIfNeeded(force: true)
      self.collectionView.layoutSubtreeIfNeeded()
      self.performScrollCommand(command)
    }
  }

  override func layout() {
    super.layout()
    if lastLayoutBoundsSize != bounds.size {
      lastLayoutBoundsSize = bounds.size
      markCollectionGeometryNeedsUpdate()
    }
    updateCollectionViewFrameIfNeeded(isInsideLayout: true)
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    if window?.isVisible == true {
      startRelativeDateRefreshTask()
    } else {
      stopRelativeDateRefreshTask()
    }
  }

  private func configureViewHierarchy() {
    wantsLayer = false

    flowLayout.scrollDirection = .vertical
    collectionView.collectionViewLayout = flowLayout
    collectionView.wantsLayer = true
    collectionView.layerContentsRedrawPolicy = .onSetNeedsDisplay
    collectionView.frame = NSRect(
      origin: .zero,
      size: NSSize(width: minimumDocumentWidth, height: UISizes.CardSize.height)
    )
    collectionView.backgroundColors = [.clear]
    collectionView.isSelectable = false
    collectionView.allowsEmptySelection = true
    collectionView.register(
      AppKitClipRecordCollectionViewItem.self,
      forItemWithIdentifier: AppKitClipRecordCollectionViewItem.identifier
    )
    collectionView.register(
      AppKitClipRecordListFooterView.self,
      forSupplementaryViewOfKind: NSCollectionView.elementKindSectionFooter,
      withIdentifier: AppKitClipRecordListFooterView.identifier
    )

    scrollView.drawsBackground = false
    scrollView.borderType = .noBorder
    scrollView.hasVerticalScroller = false
    scrollView.hasHorizontalScroller = false
    scrollView.autohidesScrollers = true
    scrollView.scrollerStyle = .overlay
    scrollView.documentView = collectionView
    scrollView.verticalScroller = nil
    scrollView.horizontalScroller = nil

    addSubview(scrollView)
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
      scrollView.topAnchor.constraint(equalTo: topAnchor),
      scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])

    emptyLabel.alignment = .center
    emptyLabel.font = .systemFont(ofSize: 34, weight: .regular)
    emptyLabel.textColor = .secondaryLabelColor
    emptyLabel.lineBreakMode = .byWordWrapping
    emptyLabel.maximumNumberOfLines = 0
    emptyLabel.isHidden = true

    addSubview(emptyLabel)
    emptyLabel.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      emptyLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
      emptyLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
      emptyLabel.topAnchor.constraint(equalTo: topAnchor, constant: 164),
    ])
  }

  @objc private func liveScrollDidStart(_: Notification) {
    coordinator?.setLiveScrolling(true)
  }

  @objc private func liveScrollDidEnd(_: Notification) {
    coordinator?.setLiveScrolling(false)
    refreshVisibleRelativeDates()
    for case let item as AppKitClipRecordCollectionViewItem in collectionView.visibleItems() {
      item.resolvePendingResourcesAfterScroll()
    }
  }

  @objc private func mainWindowDidShow(_: Notification) {
    refreshVisibleRelativeDates()
    startRelativeDateRefreshTask()
  }

  @objc private func mainWindowDidHide(_: Notification) {
    stopRelativeDateRefreshTask()
  }

  private func startRelativeDateRefreshTask() {
    guard relativeDateRefreshTask == nil else { return }
    relativeDateRefreshTask = Task { @MainActor [weak self] in
      while !Task.isCancelled {
        do {
          try await Task.sleep(for: .seconds(60), tolerance: .seconds(5))
        } catch {
          return
        }
        guard let self, self.window?.isVisible == true else {
          self?.relativeDateRefreshTask = nil
          return
        }
        self.refreshVisibleRelativeDates()
      }
    }
  }

  private func stopRelativeDateRefreshTask() {
    relativeDateRefreshTask?.cancel()
    relativeDateRefreshTask = nil
  }

  private func performScrollCommand(_ command: AppKitClipRecordListScrollCommand) {
    switch command.target {
    case .top:
      scrollToTop(animated: command.animated)
    case .bottom:
      scrollToBottom(animated: command.animated)
    case .record(let id):
      scrollToRecord(id: id, animated: command.animated)
    }
  }

  @objc private func contentViewBoundsDidChange(_: Notification) {
    guard !representedRecordIDs.isEmpty else { return }
    let clipView = scrollView.contentView
    let visibleMaxY = clipView.bounds.maxY
    let documentHeight = collectionViewDocumentHeight
    let prefetchThreshold = max(clipView.bounds.height * 1.5, 600)
    if documentHeight > 0, documentHeight - visibleMaxY <= prefetchThreshold {
      coordinator?.notifyNearEndIfNeeded(representedCount: representedRecordIDs.count)
    }
  }

  private func scrollToTop(animated: Bool) {
    setContentBoundsOrigin(.zero, animated: animated)
  }

  private func scrollToBottom(animated: Bool) {
    let clipView = scrollView.contentView
    let documentHeight = collectionViewDocumentHeight
    let maxY = max(0, documentHeight - clipView.bounds.height)
    setContentBoundsOrigin(NSPoint(x: 0, y: maxY), animated: animated)
  }

  private func scrollToRecord(id: UUID, animated: Bool) {
    guard let index = representedRecordIDs.firstIndex(of: id) else {
      return
    }

    let indexPath = IndexPath(item: index, section: 0)
    collectionView.layoutSubtreeIfNeeded()
    guard let attributes = collectionView.layoutAttributesForItem(at: indexPath) else {
      return
    }

    let clipHeight = scrollView.contentView.bounds.height
    let targetY = attributes.frame.midY - clipHeight / 2
    setContentBoundsOrigin(NSPoint(x: 0, y: targetY), animated: animated)
  }

  private func setContentBoundsOrigin(_ origin: NSPoint, animated: Bool) {
    let constrainedOrigin = constrainedContentBoundsOrigin(origin)
    let clipView = scrollView.contentView

    guard animated else {
      clipView.setBoundsOrigin(constrainedOrigin)
      scrollView.reflectScrolledClipView(clipView)
      return
    }

    NSAnimationContext.runAnimationGroup { context in
      context.duration = 0.3
      context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      clipView.animator().setBoundsOrigin(constrainedOrigin)
    } completionHandler: { [weak self] in
      guard let self else { return }
      self.scrollView.reflectScrolledClipView(self.scrollView.contentView)
    }
  }

  private func constrainedContentBoundsOrigin(_ origin: NSPoint) -> NSPoint {
    let clipView = scrollView.contentView
    let maxY = max(0, collectionViewDocumentHeight - clipView.bounds.height)
    return NSPoint(x: 0, y: min(max(origin.y, 0), maxY))
  }

  private func markCollectionGeometryNeedsUpdate() {
    needsCollectionGeometryUpdate = true
    needsLayout = true
  }

  private func updateCollectionViewFrameIfNeeded(force: Bool = false, isInsideLayout: Bool = false) {
    guard !isUpdatingCollectionGeometry else { return }
    guard force || !isAwaitingSnapshotGeometryUpdate else { return }
    guard force || needsCollectionGeometryUpdate else { return }

    isUpdatingCollectionGeometry = true
    defer {
      needsCollectionGeometryUpdate = false
      isUpdatingCollectionGeometry = false
    }

    let width = max(
      minimumDocumentWidth,
      finiteDimension(
        scrollView.contentSize.width,
        fallback: finiteDimension(bounds.width, fallback: minimumDocumentWidth)
      )
    )
    if abs(collectionView.frame.width - width) > 0.5 {
      collectionView.setFrameSize(NSSize(width: width, height: max(collectionView.frame.height, 1)))
      flowLayout.invalidateLayout()
    }

    if !isInsideLayout {
      collectionView.layoutSubtreeIfNeeded()
    }

    let visibleHeight = max(
      UISizes.CardSize.height,
      finiteDimension(
        scrollView.contentSize.height,
        fallback: finiteDimension(bounds.height, fallback: UISizes.HorizontalMainWindowHeight)
      )
    )
    let contentHeight = finiteDimension(
      flowLayout.collectionViewContentSize.height,
      fallback: visibleHeight
    )
    let height = max(visibleHeight, contentHeight)
    if abs(collectionView.frame.width - width) > 0.5
      || abs(collectionView.frame.height - height) > 0.5
    {
      collectionView.setFrameSize(NSSize(width: width, height: height))
    }
  }

  private func refreshVisibleItems(recordIDs: Set<UUID>?) {
    guard let coordinator else { return }

    for item in collectionView.visibleItems() {
      guard
        let item = item as? AppKitClipRecordCollectionViewItem,
        let recordID = item.representedRecordID
      else {
        continue
      }
      if let recordIDs, !recordIDs.contains(recordID) {
        continue
      }
      coordinator.configure(item, recordID: recordID)
    }
  }

  private func refreshVisibleFooterIfNeeded() {
    guard let coordinator else { return }

    for view in collectionView.visibleSupplementaryViews(
      ofKind: NSCollectionView.elementKindSectionFooter
    ) {
      guard let footer = view as? AppKitClipRecordListFooterView else { continue }
      coordinator.configure(footer)
    }
  }

  private func refreshVisibleRelativeDates() {
    for case let item as AppKitClipRecordCollectionViewItem in collectionView.visibleItems() {
      item.refreshRelativeDate()
    }
  }

  private func updateEmptyMessage() {
    emptyLabel.stringValue = emptyMessage ?? ""
    emptyLabel.isHidden = emptyMessage == nil
  }

  private func changedRecordIDs(from oldValue: UUID?, to newValue: UUID?) -> Set<UUID> {
    Set([oldValue, newValue].compactMap { $0 })
  }

  private var collectionViewDocumentHeight: CGFloat {
    let contentHeight = finiteDimension(
      flowLayout.collectionViewContentSize.height,
      fallback: collectionView.frame.height
    )
    return max(collectionView.frame.height, contentHeight)
  }

  private var minimumDocumentWidth: CGFloat {
    UISizes.CardSize.width + UISizes.CardMargin * 2
  }

  private func finiteDimension(_ value: CGFloat, fallback: CGFloat) -> CGFloat {
    if value.isFinite, value > 0 {
      return value
    }

    guard fallback.isFinite, fallback > 0 else {
      return 1
    }

    return fallback
  }
}

private final class AppKitClipRecordCollectionViewItem: NSCollectionViewItem {
  static let identifier = NSUserInterfaceItemIdentifier("AppKitClipRecordCollectionViewItem")

  private let cardView = AppKitClipRecordCollectionItemView(
    frame: NSRect(origin: .zero, size: UISizes.CardSize)
  )

  var representedRecordID: UUID? {
    cardView.recordID
  }

  func refreshRelativeDate() {
    cardView.refreshRelativeDate()
  }

  func resolvePendingResourcesAfterScroll() {
    cardView.resolvePendingResourcesAfterScroll()
  }

  override func loadView() {
    view = cardView
  }

  func configure(
    record: ClipRecord,
    appState: AppState,
    modelContext: ModelContext,
    colorScheme: ColorScheme,
    isLiveScrolling: Bool,
    selectedClipRecordID: UUID?,
    detailPopoverClipRecordID: UUID?,
    actionsPopoverClipRecordID: UUID?,
    onDelete: @escaping (ClipRecord) -> Void
  ) {
    cardView.configure(
      record: record,
      appState: appState,
      modelContext: modelContext,
      colorScheme: colorScheme,
      isLiveScrolling: isLiveScrolling,
      selectedClipRecordID: selectedClipRecordID,
      detailPopoverClipRecordID: detailPopoverClipRecordID,
      actionsPopoverClipRecordID: actionsPopoverClipRecordID,
      onDelete: onDelete
    )
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    cardView.prepareForReuse()
  }
}

private final class AppKitClipRecordCollectionItemView: NSView, NSDraggingSource, NSPopoverDelegate
{
  override var isFlipped: Bool { true }

  private let visualView = AppKitClipRecordCardNSView(
    frame: NSRect(origin: .zero, size: UISizes.CardSize)
  )

  private var record: ClipRecord?
  private weak var appState: AppState?
  private var modelContext: ModelContext?
  private var colorScheme: ColorScheme = .light
  private var selectedClipRecordID: UUID?
  private var detailPopoverClipRecordID: UUID?
  private var actionsPopoverClipRecordID: UUID?
  private var onDelete: ((ClipRecord) -> Void)?
  private var videoThumbnail: Data?
  private var videoMetadata: VideoFileMetadata?
  private var representedRecordID: UUID?
  private var detailPopover: NSPopover?
  private var actionsPopover: NSPopover?
  private var isProgrammaticallyClosingPopover = false
  private var isDragging = false
  private var mouseDownLocationInWindow: NSPoint?
  private var asyncResourceGeneration: UInt64 = 0
  private var asyncResourceTask: Task<Void, Never>?
  private var isLiveScrolling = false
  private var hasDeferredHTMLRichText = false

  fileprivate var recordID: UUID? {
    representedRecordID
  }

  fileprivate func refreshRelativeDate() {
    visualView.refreshRelativeDate()
  }

  fileprivate func resolvePendingResourcesAfterScroll() {
    isLiveScrolling = false
    guard hasDeferredHTMLRichText else { return }
    hasDeferredHTMLRichText = false
    renderCard()
  }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = false
    addSubview(visualView)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleVideoThumbnailUpdated(_:)),
      name: Notifications.VideoThumbnailUpdated.name,
      object: nil
    )
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  deinit {
    asyncResourceTask?.cancel()
    NotificationCenter.default.removeObserver(self)
  }

  override func layout() {
    super.layout()
    visualView.frame = bounds
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    updatePresentedPopovers()
  }

  func configure(
    record: ClipRecord,
    appState: AppState,
    modelContext: ModelContext,
    colorScheme: ColorScheme,
    isLiveScrolling: Bool,
    selectedClipRecordID: UUID?,
    detailPopoverClipRecordID: UUID?,
    actionsPopoverClipRecordID: UUID?,
    onDelete: @escaping (ClipRecord) -> Void
  ) {
    let recordChanged = representedRecordID != record.id
    if recordChanged {
      asyncResourceGeneration &+= 1
      asyncResourceTask?.cancel()
      asyncResourceTask = nil
      hasDeferredHTMLRichText = false
      closePresentedPopovers()
      videoThumbnail = nil
      videoMetadata = nil
    }

    representedRecordID = record.id
    self.record = record
    self.appState = appState
    self.modelContext = modelContext
    self.colorScheme = colorScheme
    self.isLiveScrolling = isLiveScrolling
    self.selectedClipRecordID = selectedClipRecordID
    self.detailPopoverClipRecordID = detailPopoverClipRecordID
    self.actionsPopoverClipRecordID = actionsPopoverClipRecordID
    self.onDelete = onDelete

    retainFileVideoMetadata()
    renderCard()
    updatePresentedPopovers()
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    asyncResourceGeneration &+= 1
    asyncResourceTask?.cancel()
    asyncResourceTask = nil
    hasDeferredHTMLRichText = false
    isLiveScrolling = false
    closePresentedPopovers()
    record = nil
    appState = nil
    modelContext = nil
    onDelete = nil
    videoThumbnail = nil
    videoMetadata = nil
    representedRecordID = nil
    selectedClipRecordID = nil
    detailPopoverClipRecordID = nil
    actionsPopoverClipRecordID = nil
    visualView.isHidden = true
    isDragging = false
    mouseDownLocationInWindow = nil
  }

  override func mouseDown(with event: NSEvent) {
    guard let record else { return }

    mouseDownLocationInWindow = event.locationInWindow
    selectCard()
    if event.clickCount == 2 {
      Services.shared.pasteService.paste(record)
    }
  }

  override func mouseDragged(with event: NSEvent) {
    guard
      !isDragging,
      let record,
      ClipRecordDragItemProvider.canMake(for: record),
      AppKitClipRecordListDragPolicy.shouldBeginDrag(
        from: mouseDownLocationInWindow,
        to: event.locationInWindow
      )
    else {
      return
    }

    selectCard()
    appState?.beginDraggingClipRecord(id: record.id)
    Services.shared.mainWindowManager.beginClipRecordDragMonitoring()

    let draggingItem = NSDraggingItem(pasteboardWriter: pasteboardItem(for: record))
    draggingItem.setDraggingFrame(bounds, contents: dragImage())
    isDragging = true
    beginDraggingSession(with: [draggingItem], event: event, source: self)
  }

  override func mouseUp(with event: NSEvent) {
    mouseDownLocationInWindow = nil
    super.mouseUp(with: event)
  }

  override func rightMouseDown(with event: NSEvent) {
    guard record != nil else { return }

    selectCard()
    NSMenu.popUpContextMenu(makeContextMenu(), with: event, for: self)
  }

  func draggingSession(
    _ session: NSDraggingSession,
    sourceOperationMaskFor context: NSDraggingContext
  ) -> NSDragOperation {
    .copy
  }

  func draggingSession(
    _ session: NSDraggingSession,
    endedAt screenPoint: NSPoint,
    operation: NSDragOperation
  ) {
    isDragging = false
    mouseDownLocationInWindow = nil
  }

  func popoverDidClose(_ notification: Notification) {
    guard !isProgrammaticallyClosingPopover else { return }

    if let popover = notification.object as? NSPopover {
      if popover === detailPopover {
        detailPopover = nil
        if appState?.detailPopoverClipRecordID == record?.id {
          appState?.hideDetailPopover()
        }
      }
      if popover === actionsPopover {
        actionsPopover = nil
        if appState?.actionsPopoverClipRecordID == record?.id {
          appState?.hideActionsPopover()
        }
      }
    }
  }

  @objc private func pasteMenuItem(_: NSMenuItem) {
    guard let record else { return }
    Services.shared.pasteService.paste(record)
  }

  @objc private func pasteAsPlainTextMenuItem(_: NSMenuItem) {
    guard let record else { return }
    Services.shared.pasteService.pasteAsPlainText(record)
  }

  @objc private func copyMenuItem(_: NSMenuItem) {
    guard let record else { return }
    Services.shared.pasteService.copyToPasteboard(record)
  }

  @objc private func deleteMenuItem(_: NSMenuItem) {
    guard let record else { return }
    onDelete?(record)
  }

  @objc private func moveToSpaceMenuItem(_ sender: NSMenuItem) {
    guard
      let record,
      let spaceID = sender.representedObject as? UUID
    else {
      return
    }

    let recordID = record.id
    Task {
      await Services.shared.clipSpaceStorageService.moveRecordToSpace(
        recordID: recordID,
        spaceID: spaceID
      )
    }
  }

  @objc private func createSpaceMenuItem(_: NSMenuItem) {
    guard let record else { return }

    let recordID = record.id
    Task {
      guard let newSpaceID = await Services.shared.clipSpaceStorageService.createSpace() else {
        return
      }
      await Services.shared.clipSpaceStorageService.moveRecordToSpace(
        recordID: recordID,
        spaceID: newSpaceID
      )
    }
  }

  @objc private func handleVideoThumbnailUpdated(_ notification: Notification) {
    guard
      let record,
      let message = Notifications.VideoThumbnailUpdated.makeMessage(notification),
      message.recordID == record.id,
      firstVideoFile?.id == message.fileID
    else {
      return
    }

    if let thumbnail = message.thumbnail {
      videoThumbnail = thumbnail
    }
    if let metadata = VideoFileMetadata(encoded: message.videoMetadata) {
      videoMetadata = metadata
    }
    renderCard()
  }

  private func renderCard() {
    guard let record else {
      visualView.isHidden = true
      return
    }

    visualView.isHidden = false
    let snapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: record,
      colorScheme: colorScheme,
      renderRichTextCardsAsPlainText: RichTextCardRenderingPolicy.rendersListCardsAsPlainText,
      videoThumbnail: videoThumbnail,
      videoMetadata: videoMetadata,
      preferCachedResourcesOnly: true
    )
    visualView.configure(snapshot: snapshot, isSelected: record.id == selectedClipRecordID)

    if snapshot.hasPendingAsyncResources {
      let allowMainThreadHTML = !isLiveScrolling
      if record.type == .richText && record.richTextFormat == .html && !allowMainThreadHTML {
        hasDeferredHTMLRichText = true
      } else {
        hasDeferredHTMLRichText = false
      }
      asyncResourceGeneration &+= 1
      asyncResourceTask?.cancel()
      let generation = asyncResourceGeneration
      let targetRecordID = record.id
      asyncResourceTask = Task { @MainActor [weak self] in
        await AppKitClipRecordCardSnapshotCache.shared.prepareAsyncResources(
          for: record,
          allowMainThreadHTML: allowMainThreadHTML
        )
        guard
          let self,
          !Task.isCancelled,
          self.asyncResourceGeneration == generation,
          self.representedRecordID == targetRecordID
        else {
          return
        }
        self.asyncResourceTask = nil
        let refreshedSnapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
          clipRecord: record,
          colorScheme: self.colorScheme,
          renderRichTextCardsAsPlainText: RichTextCardRenderingPolicy.rendersListCardsAsPlainText,
          videoThumbnail: self.videoThumbnail,
          videoMetadata: self.videoMetadata,
          preferCachedResourcesOnly: !allowMainThreadHTML
        )
        self.visualView.configure(
          snapshot: refreshedSnapshot,
          isSelected: targetRecordID == self.selectedClipRecordID
        )
      }
    }
  }

  private func selectCard() {
    guard let record else { return }
    appState?.selectClipRecord(record)
    selectedClipRecordID = record.id
    renderCard()
  }

  private func makeContextMenu() -> NSMenu {
    let menu = NSMenu()

    let pasteItem = menuItem(
      title: L10n.shared["menu.paste"],
      systemImage: "document.on.clipboard",
      action: #selector(pasteMenuItem(_:)),
      keyEquivalent: "\r"
    )
    menu.addItem(pasteItem)

    let pasteAsPlainTextItem = menuItem(
      title: L10n.shared["menu.paste_as_plain_text"],
      systemImage: "text.justify.left",
      action: #selector(pasteAsPlainTextMenuItem(_:)),
      keyEquivalent: "\r"
    )
    pasteAsPlainTextItem.keyEquivalentModifierMask = [.command]
    pasteAsPlainTextItem.isEnabled =
      record.map {
        Services.shared.pasteService.canPasteAsPlainText($0)
      } ?? false
    menu.addItem(pasteAsPlainTextItem)

    let copyItem = menuItem(
      title: L10n.shared["menu.copy"],
      systemImage: "document.on.document",
      action: #selector(copyMenuItem(_:))
    )
    menu.addItem(copyItem)

    menu.addItem(.separator())

    let deleteItem = menuItem(
      title: L10n.shared["menu.delete"],
      systemImage: "trash",
      action: #selector(deleteMenuItem(_:))
    )
    menu.addItem(deleteItem)

    menu.addItem(.separator())

    let addToSpaceItem = menuItem(
      title: L10n.shared["menu.add_to_space"],
      systemImage: "circle.hexagonpath",
      action: nil
    )
    addToSpaceItem.submenu = makeSpacesSubmenu()
    menu.addItem(addToSpaceItem)

    return menu
  }

  private func makeSpacesSubmenu() -> NSMenu {
    let menu = NSMenu()
    let currentSpaceID = record?.space?.id

    for space in fetchSpaces() {
      let item = NSMenuItem(
        title: "\(space.icon) \(space.name)",
        action: #selector(moveToSpaceMenuItem(_:)),
        keyEquivalent: ""
      )
      item.target = self
      item.representedObject = space.id
      item.state = currentSpaceID == space.id ? .on : .off
      menu.addItem(item)
    }

    menu.addItem(.separator())

    let newSpaceItem = menuItem(
      title: L10n.shared["menu.new_space"],
      systemImage: "plus",
      action: #selector(createSpaceMenuItem(_:))
    )
    menu.addItem(newSpaceItem)

    return menu
  }

  private func menuItem(
    title: String,
    systemImage: String?,
    action: Selector?,
    keyEquivalent: String = ""
  ) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
    item.target = self
    item.keyEquivalentModifierMask = []
    if let systemImage {
      item.image = NSImage(systemSymbolName: systemImage, accessibilityDescription: nil)
    }
    return item
  }

  private func fetchSpaces() -> [ClipSpace] {
    guard let modelContext else {
      return []
    }

    let descriptor = FetchDescriptor<ClipSpace>(
      sortBy: [
        SortDescriptor(\ClipSpace.sortOrder, order: .forward),
        SortDescriptor(\ClipSpace.createdAt, order: .forward),
      ]
    )
    return (try? modelContext.fetch(descriptor)) ?? []
  }

  private func updatePresentedPopovers() {
    updateDetailPopover()
    updateActionsPopover()
  }

  private func updateDetailPopover() {
    guard
      let record,
      let appState,
      detailPopoverClipRecordID == record.id,
      window != nil
    else {
      closeDetailPopover()
      return
    }

    guard detailPopover == nil else {
      return
    }

    let popover = NSPopover()
    popover.behavior = .transient
    popover.delegate = self
    popover.contentViewController = NSHostingController(
      rootView: AnyView(
        ClipRecordDetailPopoverView(clipRecord: record)
          .environment(appState)
      )
    )
    detailPopover = popover
    popover.show(relativeTo: bounds, of: self, preferredEdge: .maxY)
  }

  private func updateActionsPopover() {
    guard
      let record,
      let appState,
      actionsPopoverClipRecordID == record.id,
      window != nil
    else {
      closeActionsPopover()
      return
    }

    guard actionsPopover == nil else {
      return
    }

    let popover = NSPopover()
    popover.behavior = .transient
    popover.delegate = self
    popover.contentViewController = NSHostingController(
      rootView: AnyView(actionsPopoverContent(record: record, appState: appState))
    )
    actionsPopover = popover
    popover.show(relativeTo: bounds, of: self, preferredEdge: .maxY)
  }

  private func actionsPopoverContent(record: ClipRecord, appState: AppState) -> some View {
    ActionsPanelView(
      clipRecord: record,
      onClose: {
        appState.hideActionsPopover()
      },
      onPaste: { action in
        guard action.isOutputValid else {
          return
        }

        appState.hideActionsPopover()
        Services.shared.pasteService.pasteText(action.output, from: record)
      },
      onSaveAndPaste: { action in
        guard action.isOutputValid else {
          return
        }

        appState.hideActionsPopover()
        Task { @MainActor in
          let source = ClipRecordSource(
            name: Constants.appName,
            bundleId: Constants.bundleIdentifier
          )
          switch action.outputType {
          case .color:
            _ = await Services.shared.clipRecordStorageService.addColor(
              source: source,
              text: action.output,
              color: action.output,
              colorFormat: action.colorFormat ?? .hex
            )
          case .text:
            _ = await Services.shared.clipRecordStorageService.addText(
              source: source,
              text: action.output
            )
          case .image, .files, .video, .richText, .link:
            break
          }
          Services.shared.pasteService.pasteText(action.output, from: record)
        }
      }
    )
    .environment(appState)
  }

  private func closePresentedPopovers() {
    closeDetailPopover()
    closeActionsPopover()
  }

  private func closeDetailPopover() {
    guard let detailPopover else { return }

    isProgrammaticallyClosingPopover = true
    detailPopover.close()
    isProgrammaticallyClosingPopover = false
    self.detailPopover = nil
  }

  private func closeActionsPopover() {
    guard let actionsPopover else { return }

    isProgrammaticallyClosingPopover = true
    actionsPopover.close()
    isProgrammaticallyClosingPopover = false
    self.actionsPopover = nil
  }

  private func dragImage() -> NSImage {
    let image = NSImage(size: bounds.size)
    guard let representation = visualView.bitmapImageRepForCachingDisplay(in: visualView.bounds)
    else {
      return image
    }

    visualView.cacheDisplay(in: visualView.bounds, to: representation)
    image.addRepresentation(representation)
    return image
  }

  private func pasteboardItem(for record: ClipRecord) -> NSPasteboardItem {
    let item = NSPasteboardItem()
    item.setString(
      record.id.uuidString,
      forType: NSPasteboard.PasteboardType(ClipRecordInternalDrag.recordType.identifier)
    )

    switch record.type {
    case .text, .color:
      setString(record.text, on: item)
    case .link:
      setString(record.text, on: item)
      if let text = record.text, let url = URL(string: text) {
        item.setString(url.absoluteString, forType: .URL)
      }
    case .richText:
      setString(record.text, on: item)
      if let richText = record.richText {
        switch record.richTextFormat ?? .rtf {
        case .rtf:
          item.setString(richText, forType: .rtf)
        case .html:
          item.setString(richText, forType: .html)
        }
      }
    case .image:
      if let imageFilePath = record.imageFilePath {
        let url = URL(fileURLWithPath: imageFilePath)
        item.setString(url.absoluteString, forType: .fileURL)
      } else if let imageThumbnail = record.imageThumbnail,
        let image = NSImage(data: imageThumbnail),
        let data = image.tiffRepresentation
      {
        item.setData(data, forType: .tiff)
      }
    case .files, .video:
      let urls = (record.files ?? []).map { URL(fileURLWithPath: $0.path) }
      if let firstURL = urls.first {
        item.setString(firstURL.absoluteString, forType: .fileURL)
      }
      setString(urls.map(\.path).joined(separator: "\n"), on: item)
    }

    return item
  }

  private func setString(_ text: String?, on item: NSPasteboardItem) {
    guard let text, !text.isEmpty else {
      return
    }
    item.setString(text, forType: .string)
  }

  private var firstVideoFile: FileRecord? {
    guard record?.type == .video else {
      return nil
    }
    return record?.files?.first
  }

  private func retainFileVideoMetadata() {
    guard let file = firstVideoFile else {
      return
    }

    if let thumbnail = VideoThumbnailCache.thumbnail(for: file) {
      videoThumbnail = thumbnail
    }
    videoMetadata = VideoFileMetadataCache.metadata(for: file)
  }
}

private final class AppKitClipRecordListFooterView: NSView, NSCollectionViewElement {
  static let identifier = NSUserInterfaceItemIdentifier("AppKitClipRecordListFooterView")

  private var hostingView: NSHostingView<AnyView>?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = false
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configure(title: String, action: @escaping () -> Void) {
    let rootView = AnyView(
      AppKitClipRecordListBackToTopButton(title: title, action: action)
    )

    if let hostingView {
      hostingView.rootView = rootView
      return
    }

    let hostingView = NSHostingView(rootView: rootView)
    hostingView.translatesAutoresizingMaskIntoConstraints = false
    addSubview(hostingView)
    NSLayoutConstraint.activate([
      hostingView.leadingAnchor.constraint(equalTo: leadingAnchor),
      hostingView.trailingAnchor.constraint(equalTo: trailingAnchor),
      hostingView.topAnchor.constraint(equalTo: topAnchor),
      hostingView.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
    self.hostingView = hostingView
  }
}

private struct AppKitClipRecordListBackToTopButton: View {
  let title: String
  let action: () -> Void

  var body: some View {
    HStack {
      Button(action: action) {
        Text(title)
          .foregroundStyle(.secondary)
          .font(.system(size: 13, weight: .medium))
      }
      .buttonStyle(.glass)
      .buttonBorderShape(.capsule)
      .contentShape(.capsule)
      .controlSize(.large)
      .frame(maxWidth: .infinity, alignment: .center)
    }
    .padding(.vertical, 16)
  }
}
