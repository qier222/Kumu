import AppKit
import Logging
import os.signpost
import SwiftUI

struct AppKitClipRecordCardView: View {
  let clipRecord: ClipRecord
  let onDelete: (ClipRecord) -> Void

  @Environment(AppState.self) private var appState
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject private var l10n = L10n.shared
  @State private var videoThumbnail: Data?
  @State private var videoMetadata: VideoFileMetadata?

  private let logger = Logger(label: Constants.loggerLabel("appkit-card-view"))

  var body: some View {
    let snapshot = AppKitClipRecordCardSnapshotCache.shared.snapshot(
      clipRecord: clipRecord,
      colorScheme: colorScheme,
      renderRichTextCardsAsPlainText: RichTextCardRenderingPolicy.rendersListCardsAsPlainText,
      videoThumbnail: videoThumbnail,
      videoMetadata: videoMetadata
    )
    let isSelected = clipRecord.id == appState.selectedClipRecord?.id
    let baseCard = cardBody(snapshot: snapshot, isSelected: isSelected)

    if ClipRecordDragItemProvider.canMake(for: clipRecord) {
      baseCard
        .onDrag {
          selectCard()
          logger.info("开始拖拽卡片: \(clipRecord.id.uuidString)")
          appState.beginDraggingClipRecord(id: clipRecord.id)
          Services.shared.mainWindowManager.beginClipRecordDragMonitoring()
          return ClipRecordDragItemProvider.make(for: clipRecord) ?? NSItemProvider()
        } preview: {
          AppKitClipRecordCardVisualView(snapshot: snapshot, isSelected: false)
            .frame(width: UISizes.CardSize.width, height: UISizes.CardSize.height)
            .opacity(0.92)
        }
    } else {
      baseCard
    }
  }

  private func cardBody(snapshot: AppKitClipRecordCardSnapshot, isSelected: Bool) -> some View {
    AppKitClipRecordCardVisualView(snapshot: snapshot, isSelected: isSelected)
      .frame(width: UISizes.CardSize.width, height: UISizes.CardSize.height)
      .background(
        CardMouseDownMonitor(
          onLeftMouseDown: { clickCount in
            selectCard()
            if clickCount == 2 {
              paste(clipRecord)
            }
          },
          onRightMouseDown: {
            selectCard()
          }
        )
      )
      .contentShape(RoundedRectangle(cornerRadius: AppKitCardMetrics.cornerRadius))
      .contextMenu {
        CardContextMenu(clipRecord: clipRecord) {
          onDelete(clipRecord)
        }
      }
      .popover(
        isPresented: actionsPopoverBinding,
        attachmentAnchor: .rect(.bounds),
        arrowEdge: .top
      ) {
        ActionsPanelView(
          clipRecord: clipRecord,
          onClose: {
            appState.hideActionsPopover()
          },
          onPaste: { action in
            guard action.isOutputValid else {
              return
            }

            appState.hideActionsPopover()
            Services.shared.pasteService.pasteText(action.output, from: clipRecord)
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
              Services.shared.pasteService.pasteText(action.output, from: clipRecord)
            }
          }
        )
        .environment(appState)
      }
      .popover(
        isPresented: detailPopoverBinding,
        attachmentAnchor: .rect(.bounds),
        arrowEdge: .top
      ) {
        ClipRecordDetailPopoverView(clipRecord: clipRecord)
          .environment(appState)
      }
      .onAppear(perform: retainFileVideoMetadata)
      .onChange(of: firstVideoFile?.videoThumbnail) {
        retainFileVideoMetadata()
      }
      .onChange(of: firstVideoFile?.videoMetadata) {
        retainFileVideoMetadata()
      }
      .onReceive(
        NotificationCenter.default.publisher(for: Notifications.VideoThumbnailUpdated.name)
      ) { notification in
        guard
          let message = Notifications.VideoThumbnailUpdated.makeMessage(notification),
          message.recordID == clipRecord.id,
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
      }
  }

  private var firstVideoFile: FileRecord? {
    guard clipRecord.type == .video else {
      return nil
    }
    return clipRecord.files?.first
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

  private var actionsPopoverBinding: Binding<Bool> {
    Binding(
      get: {
        appState.actionsPopoverClipRecordID == clipRecord.id
      },
      set: { isPresented in
        if isPresented {
          appState.showActionsPopover(for: clipRecord)
        } else if appState.actionsPopoverClipRecordID == clipRecord.id {
          appState.hideActionsPopover()
        }
      }
    )
  }

  private var detailPopoverBinding: Binding<Bool> {
    Binding(
      get: {
        appState.detailPopoverClipRecordID == clipRecord.id
      },
      set: { isPresented in
        if isPresented {
          appState.showDetailPopover(for: clipRecord)
        } else if appState.detailPopoverClipRecordID == clipRecord.id {
          appState.hideDetailPopover()
        }
      }
    )
  }

  private func paste(_ record: ClipRecord) {
    Services.shared.pasteService.paste(record)
  }

  private func selectCard() {
    appState.selectClipRecord(clipRecord)
  }
}

private struct AppKitClipRecordCardVisualView: NSViewRepresentable {
  let snapshot: AppKitClipRecordCardSnapshot
  let isSelected: Bool

  func makeNSView(context _: Context) -> AppKitClipRecordCardNSView {
    let view = AppKitClipRecordCardNSView()
    view.configure(snapshot: snapshot, isSelected: isSelected)
    return view
  }

  func updateNSView(_ nsView: AppKitClipRecordCardNSView, context _: Context) {
    nsView.configure(snapshot: snapshot, isSelected: isSelected)
  }
}

struct AppKitClipRecordCardSnapshot {
  fileprivate let fingerprint: AppKitClipRecordCardSnapshotFingerprint
  fileprivate let type: ClipRecordType
  fileprivate let colorScheme: ColorScheme
  fileprivate let bottom: AppKitCardBottomSnapshot?
  fileprivate let content: AppKitCardContentSnapshot
  let hasPendingAsyncResources: Bool

  fileprivate var estimatedCacheCost: Int {
    let bottomCost = bottom.map {
      ($0.title.utf8.count + ($0.extraInfo?.utf8.count ?? 0)) * 2
    } ?? 0
    return max(content.estimatedCacheCost + bottomCost, 1)
  }

  var richTextPayload: RichTextCardPayload? {
    if case .richText(let payload, _, _) = content {
      return payload
    }
    return nil
  }

  init(
    clipRecord: ClipRecord,
    colorScheme: ColorScheme,
    renderRichTextCardsAsPlainText: Bool,
    videoThumbnail: Data?,
    videoMetadata: VideoFileMetadata?,
    fingerprint: AppKitClipRecordCardSnapshotFingerprint,
    preferCachedResourcesOnly: Bool = false
  ) {
    self.fingerprint = fingerprint
    self.type = clipRecord.type
    self.colorScheme = colorScheme
    var pendingAsync = false

    switch clipRecord.type {
    case .image:
      let format = clipRecord.imageFormat?.rawValue.uppercased()
      let title = format.map {
        String(format: L10n.shared["card.title_image_with_format"], $0)
      } ?? L10n.shared["card.title_image"]
      let imageKey = AppKitCardImageCacheKey.imageThumbnail(for: clipRecord)
      let image: NSImage?
      let isLoading: Bool
      if let cached = ImageRenderCache.shared.cachedImage(forKey: imageKey) {
        image = cached
        isLoading = false
      } else if preferCachedResourcesOnly {
        image = nil
        isLoading = true
        pendingAsync = true
      } else {
        image = clipRecord.imageThumbnail.flatMap { data in
          ImageRenderCache.shared.image(
            forKey: imageKey,
            data: data,
            maxPixelSize: AppKitCardImageLimits.cardMediaMaxPixelSize
          )
        }
        isLoading = false
      }
      content = .image(
        image: image,
        imageSize: image?.size,
        failedText: L10n.shared["card.image_load_failed"],
        isLoading: isLoading
      )
      bottom = AppKitCardBottomSnapshot(
        clipRecord: clipRecord,
        title: title,
        extraInfo: "\(clipRecord.imageWidth ?? 0)x\(clipRecord.imageHeight ?? 0)"
      )

    case .color:
      let displayValue = clipRecord.text ?? ""
      let color = ColorUtils.rgbStringToColor(clipRecord.color ?? "").map { NSColor($0) }
      content = .color(
        displayText: displayValue,
        color: color ?? .clear,
        fingerprint: AppKitClipRecordCardSnapshot.bitFingerprint8FNV1a(clipRecord.color ?? "")
      )
      bottom = AppKitCardBottomSnapshot(
        clipRecord: clipRecord,
        title: "Color",
        extraInfo: ColorUtils.getColorFormat(displayValue)
      )

    case .link:
      let url = URL(string: clipRecord.text ?? "")
      let (faviconImage, faviconPending) = AppKitClipRecordCardSnapshot.linkFaviconImage(
        for: clipRecord,
        preferCachedOnly: preferCachedResourcesOnly
      )
      if faviconPending {
        pendingAsync = true
      }
      let previewKey = AppKitCardImageCacheKey.linkPreview(for: clipRecord)
      let previewImage: NSImage?
      if let cachedPreview = ImageRenderCache.shared.cachedImage(forKey: previewKey) {
        previewImage = cachedPreview
      } else if preferCachedResourcesOnly {
        previewImage = nil
        pendingAsync = true
      } else {
        previewImage = clipRecord.linkImage.flatMap { data in
          ImageRenderCache.shared.image(
            forKey: previewKey,
            data: data,
            maxPixelSize: AppKitCardImageLimits.cardMediaMaxPixelSize
          )
        }
      }
      content = .link(
        title: clipRecord.linkTitle ?? url?.displayHostPort ?? "",
        subtitle: url?.displayHostPortWithPath ?? "",
        favicon: faviconImage,
        preview: previewImage
      )
      bottom = AppKitCardBottomSnapshot(clipRecord: clipRecord, title: L10n.shared["card.title_link"])

    case .richText:
      let payload: RichTextCardPayload?
      if renderRichTextCardsAsPlainText {
        payload = nil
      } else if preferCachedResourcesOnly {
        if let cached = RichTextCardPayloadResolver.cachedPayload(for: clipRecord) {
          payload = cached
        } else {
          payload = nil
          if clipRecord.richTextFormat != nil {
            pendingAsync = true
          }
        }
      } else {
        payload = RichTextCardPayloadResolver.payload(for: clipRecord)
      }
      content = .richText(
        payload: payload,
        fallbackText: Self.displayText(for: clipRecord, lineLimit: 15),
        isMonospaced: MonospacedApps.isMonospaced(bundleId: clipRecord.sourceAppBundleId ?? "")
      )
      bottom = AppKitCardBottomSnapshot(
        clipRecord: clipRecord,
        title: L10n.shared["card.title_rich_text"],
        extraInfo: String(format: L10n.shared["card.info_characters"], clipRecord.textCount ?? 0)
      )

    case .video:
      if let file = clipRecord.files?.first {
        let url = FileUtils.normalizedFileURL(fromPath: file.path)
        let ext = FileUtils.fileExtension(of: url)
        let fileExtension = ext.isEmpty ? nil : ext.uppercased()
        let thumbnailData = videoThumbnail ?? VideoThumbnailCache.thumbnail(for: file)
        let thumbnail: NSImage?
        if let data = thumbnailData {
          let videoKey = AppKitCardImageCacheKey.videoThumbnail(
            fileID: file.id,
            renderRevision: clipRecord.renderRevision ?? 0,
            data: data
          )
          if let cached = ImageRenderCache.shared.cachedImage(forKey: videoKey) {
            thumbnail = cached
          } else if preferCachedResourcesOnly {
            thumbnail = nil
            pendingAsync = true
          } else {
            thumbnail = ImageRenderCache.shared.image(
              forKey: videoKey,
              data: data,
              maxPixelSize: AppKitCardImageLimits.cardMediaMaxPixelSize
            )
          }
        } else {
          thumbnail = nil
        }
        let metadata = videoMetadata ?? VideoFileMetadataCache.metadata(for: file)
        let icon: NSImage
        if preferCachedResourcesOnly {
          if let cachedIcon = FileIconProvider.cachedFinderIcon(forPath: file.path, size: 72) {
            icon = cachedIcon
          } else {
            icon = NSImage()
            pendingAsync = true
          }
        } else {
          icon = FileIconProvider.finderIcon(forPath: file.path, size: 72)
        }
        content = .video(
          pathPrefix: Self.pathPrefix(for: url),
          filename: FileUtils.filename(of: url),
          icon: icon,
          thumbnail: thumbnail,
          duration: VideoDurationFormatter.string(from: metadata?.duration)
        )
        let videoTitle = L10n.shared["card.title_video"]
        bottom = AppKitCardBottomSnapshot(
          clipRecord: clipRecord,
          title: fileExtension.map { "\($0) \(videoTitle)" } ?? videoTitle,
          extraInfo: DataSizeUtils.formatBytesToReadableSize(file.size)
        )
      } else {
        content = .emptyFiles(text: L10n.shared["card.no_files"])
        bottom = nil
      }

    case .files:
      let files = clipRecord.files ?? []
      if files.isEmpty {
        content = .emptyFiles(text: L10n.shared["card.no_files"])
        bottom = nil
      } else if files.count == 1, let file = files.first {
        let url = FileUtils.normalizedFileURL(fromPath: file.path)
        let ext = file.isDirectory ? "directory" : FileUtils.fileExtension(of: url)
        let fileExtension = ext.isEmpty ? nil : ext.uppercased()
        let icon: NSImage
        if preferCachedResourcesOnly {
          if let cachedIcon = FileIconProvider.cachedFinderIcon(forPath: file.path, size: 72) {
            icon = cachedIcon
          } else {
            icon = NSImage()
            pendingAsync = true
          }
        } else {
          icon = FileIconProvider.finderIcon(forPath: file.path, size: 72)
        }
        content = .singleFile(
          pathPrefix: Self.pathPrefix(for: url),
          filename: FileUtils.filename(of: url),
          icon: icon
        )
        let fileTitle =
          fileExtension.map {
            String(format: L10n.shared["card.title_file_with_format"], $0)
          } ?? L10n.shared["card.title_file"]
        bottom = AppKitCardBottomSnapshot(
          clipRecord: clipRecord,
          title: file.isDirectory ? L10n.shared["card.title_folder"] : fileTitle,
          extraInfo: DataSizeUtils.formatBytesToReadableSize(file.size)
        )
      } else {
        let sortedFiles = files.sorted { $0.createdAt < $1.createdAt }
        content = .multipleFiles(
          sortedFiles.prefix(6).map { file in
            let icon: NSImage
            if preferCachedResourcesOnly {
              if let cachedIcon = FileIconProvider.cachedFinderIcon(forPath: file.path, size: 24) {
                icon = cachedIcon
              } else {
                icon = NSImage()
                pendingAsync = true
              }
            } else {
              icon = FileIconProvider.finderIcon(forPath: file.path, size: 24)
            }
            return AppKitMultipleFileSnapshot(
              filename: String(file.path.split(separator: "/").last ?? ""),
              detail: FilesCardLocalization.multipleFileItemInfo(for: file),
              icon: icon
            )
          }
        )
        bottom = AppKitCardBottomSnapshot(
          clipRecord: clipRecord,
          title: FilesCardLocalization.multipleFilesTitle(count: sortedFiles.count),
          extraInfo: DataSizeUtils.formatBytesToReadableSize(
            sortedFiles.reduce(0) { $0 + $1.size }
          )
        )
      }

    case .text:
      content = .text(
        text: Self.displayText(for: clipRecord, lineLimit: 15),
        isMonospaced: MonospacedApps.isMonospaced(bundleId: clipRecord.sourceAppBundleId ?? "")
      )
      bottom = AppKitCardBottomSnapshot(
        clipRecord: clipRecord,
        title: L10n.shared["card.title_text"],
        extraInfo: String(format: L10n.shared["card.info_characters"], clipRecord.textCount ?? 0)
      )
    }

    self.hasPendingAsyncResources = pendingAsync
  }

  private static func displayText(for clipRecord: ClipRecord, lineLimit: Int) -> String {
    let text = clipRecord.text ?? clipRecord.richText ?? ""
    guard lineLimit > 0, !text.isEmpty else {
      return ""
    }

    // A card can only expose a small fraction of this text (~15 lines x ~32 chars). Stop before
    // copying or laying out an arbitrarily large single line while keeping generous headroom.
    let characterLimit = 1_200
    var result = String()
    result.reserveCapacity(min(characterLimit, 512))
    var index = text.startIndex
    var lineCount = 1
    var characterCount = 0

    while index < text.endIndex, characterCount < characterLimit {
      let character = text[index]
      if character == "\r" || character == "\n" {
        guard lineCount < lineLimit else {
          break
        }

        result.append("\n")
        lineCount += 1
        let nextIndex = text.index(after: index)
        if character == "\r", nextIndex < text.endIndex, text[nextIndex] == "\n" {
          index = text.index(after: nextIndex)
        } else {
          index = nextIndex
        }
        continue
      }

      result.append(character)
      characterCount += 1
      index = text.index(after: index)
    }

    return result
  }

  private static func pathPrefix(for url: URL) -> String {
    let directoryPath = url.deletingLastPathComponent().path
    return directoryPath == "/" ? "/" : "\(directoryPath)/"
  }

  private static func linkFaviconImage(
    for clipRecord: ClipRecord,
    preferCachedOnly: Bool
  ) -> (image: NSImage?, isPending: Bool) {
    if let path = clipRecord.linkFaviconFilePath {
      if let cached = LinkFaviconFileStorage.shared.cachedFavicon(path: path) {
        return (cached, false)
      }
      if preferCachedOnly {
        return (nil, true)
      }
      if let image = LinkFaviconFileStorage.shared.loadFavicon(path: path) {
        return (image, false)
      }
    }

    let faviconKey = AppKitCardImageCacheKey.linkFavicon(for: clipRecord)
    if let cached = ImageRenderCache.shared.cachedImage(forKey: faviconKey) {
      return (cached, false)
    }
    if preferCachedOnly {
      return (nil, true)
    }
    if let favicon = clipRecord.linkFavicon {
      return (
        ImageRenderCache.shared.image(
          forKey: faviconKey,
          data: favicon,
          maxPixelSize: AppKitCardImageLimits.faviconMaxPixelSize
        ),
        false
      )
    }

    return (nil, false)
  }

  private static func bitFingerprint8FNV1a(_ input: String) -> [Int] {
    let bytes = Array(input.utf8)
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    let prime: UInt64 = 0x100_0000_01b3
    for byte in bytes {
      hash ^= UInt64(byte)
      hash &*= prime
    }
    let firstByte = UInt8(truncatingIfNeeded: hash)
    return (0..<8).reversed().map { ((firstByte >> $0) & 0x01) == 1 ? 1 : 0 }
  }
}

private enum AppKitCardImageLimits {
  static let cardMediaMaxPixelSize = Int((UISizes.CardContentWidth * 2).rounded(.up))
  static let faviconMaxPixelSize = 32
}

private enum AppKitCardImageCacheKey {
  static func imageThumbnail(for record: ClipRecord) -> String {
    joined("image-card-thumbnail", record.id, record.renderRevision ?? 0)
  }

  static func linkPreview(for record: ClipRecord) -> String {
    joined("link-preview", record.id, record.renderRevision ?? 0)
  }

  static func linkFavicon(for record: ClipRecord) -> String {
    joined("link-favicon-data", record.id, record.renderRevision ?? 0)
  }

  static func videoThumbnail(fileID: UUID, renderRevision: Int, data: Data) -> String {
    [
      "video-thumbnail",
      fileID.uuidString,
      "\(renderRevision)",
      smallDataRevision(data),
    ].joined(separator: ":")
  }

  private static func joined(_ prefix: String, _ recordID: UUID, _ renderRevision: Int) -> String {
    [prefix, recordID.uuidString, "\(renderRevision)"].joined(separator: ":")
  }

  private static func smallDataRevision(_ data: Data) -> String {
    let prefix = Data(data.prefix(8)).base64EncodedString()
    let suffix = Data(data.suffix(8)).base64EncodedString()
    return "\(data.count)-\(prefix)-\(suffix)"
  }
}

final class AppKitClipRecordCardSnapshotCache {
  static let shared = AppKitClipRecordCardSnapshotCache()

  private let cache: NSCache<NSString, SnapshotBox>

  private init() {
    let cache = NSCache<NSString, SnapshotBox>()
    cache.countLimit = 128
    cache.totalCostLimit = 16 * 1024 * 1024
    self.cache = cache
  }

  func clearCache() {
    cache.removeAllObjects()
  }

  func snapshot(
    clipRecord: ClipRecord,
    colorScheme: ColorScheme,
    renderRichTextCardsAsPlainText: Bool,
    videoThumbnail: Data?,
    videoMetadata: VideoFileMetadata?,
    preferCachedResourcesOnly: Bool = false
  ) -> AppKitClipRecordCardSnapshot {
    let fingerprint = AppKitClipRecordCardSnapshotFingerprint(
      clipRecord: clipRecord,
      colorScheme: colorScheme,
      renderRichTextCardsAsPlainText: renderRichTextCardsAsPlainText,
      videoThumbnail: videoThumbnail,
      videoMetadata: videoMetadata
    )
    let cacheKey = fingerprint.cacheKey as NSString

    if let cached = cache.object(forKey: cacheKey), cached.snapshot.fingerprint == fingerprint {
      AppKitCardPerformanceSignposts.snapshotHit()
      return cached.snapshot
    }

    AppKitCardPerformanceSignposts.snapshotMiss()
    let snapshot = AppKitClipRecordCardSnapshot(
      clipRecord: clipRecord,
      colorScheme: colorScheme,
      renderRichTextCardsAsPlainText: renderRichTextCardsAsPlainText,
      videoThumbnail: videoThumbnail,
      videoMetadata: videoMetadata,
      fingerprint: fingerprint,
      preferCachedResourcesOnly: preferCachedResourcesOnly
    )
    if !snapshot.hasPendingAsyncResources {
      cache.setObject(
        SnapshotBox(snapshot: snapshot),
        forKey: cacheKey,
        cost: snapshot.estimatedCacheCost
      )
    }
    return snapshot
  }

  /// Prepares any off-main-thread resources (images, favicons, file icons, RTF payloads) for a
  /// record so a subsequent `snapshot(...)` call hits warm in-memory caches with zero main-thread
  /// decoding or disk I/O. HTML rich text requires main-thread WebKit parsing and is only run when
  /// `allowMainThreadHTML` is true (i.e. when not actively live-scrolling).
  func prepareAsyncResources(
    for clipRecord: ClipRecord,
    allowMainThreadHTML: Bool = true
  ) async {
    let type = clipRecord.type
    let imageWork: (key: String, data: Data, maxPixelSize: Int)? = {
      guard type == .image else { return nil }
      let key = AppKitCardImageCacheKey.imageThumbnail(for: clipRecord)
      guard ImageRenderCache.shared.cachedImage(forKey: key) == nil,
        let data = clipRecord.imageThumbnail
      else {
        return nil
      }
      return (key, data, AppKitCardImageLimits.cardMediaMaxPixelSize)
    }()

    let linkPreviewWork: (key: String, data: Data, maxPixelSize: Int)? = {
      guard type == .link else { return nil }
      let key = AppKitCardImageCacheKey.linkPreview(for: clipRecord)
      guard ImageRenderCache.shared.cachedImage(forKey: key) == nil,
        let data = clipRecord.linkImage
      else {
        return nil
      }
      return (key, data, AppKitCardImageLimits.cardMediaMaxPixelSize)
    }()

    let faviconPath = type == .link ? clipRecord.linkFaviconFilePath : nil
    let linkFaviconDataWork: (key: String, data: Data, maxPixelSize: Int)? = {
      guard type == .link, faviconPath == nil else { return nil }
      let key = AppKitCardImageCacheKey.linkFavicon(for: clipRecord)
      guard ImageRenderCache.shared.cachedImage(forKey: key) == nil,
        let data = clipRecord.linkFavicon
      else {
        return nil
      }
      return (key, data, AppKitCardImageLimits.faviconMaxPixelSize)
    }()

    let videoThumbnailWork: (key: String, data: Data, maxPixelSize: Int)? = {
      guard type == .video,
        let file = clipRecord.files?.first,
        let data = VideoThumbnailCache.thumbnail(for: file)
      else {
        return nil
      }
      let key = AppKitCardImageCacheKey.videoThumbnail(
        fileID: file.id,
        renderRevision: clipRecord.renderRevision ?? 0,
        data: data
      )
      guard ImageRenderCache.shared.cachedImage(forKey: key) == nil else { return nil }
      return (key, data, AppKitCardImageLimits.cardMediaMaxPixelSize)
    }()

    let fileRequests: [(path: String, size: CGFloat)] = {
      switch type {
      case .video:
        if let file = clipRecord.files?.first,
          FileIconProvider.cachedFinderIcon(forPath: file.path, size: 72) == nil
        {
          return [(file.path, 72)]
        }
        return []
      case .files:
        let files = clipRecord.files ?? []
        if files.count == 1, let file = files.first {
          return FileIconProvider.cachedFinderIcon(forPath: file.path, size: 72) == nil
            ? [(file.path, 72)] : []
        }
        return files.sorted { $0.createdAt < $1.createdAt }.prefix(6).compactMap { file in
          FileIconProvider.cachedFinderIcon(forPath: file.path, size: 24) == nil
            ? (file.path, 24) : nil
        }
      default:
        return []
      }
    }()

    let shouldPrepareRTF =
      type == .richText
      && !RichTextCardRenderingPolicy.rendersListCardsAsPlainText
      && clipRecord.richTextFormat == .rtf
      && RichTextCardPayloadResolver.cachedPayload(for: clipRecord) == nil
    let shouldPrepareHTML =
      allowMainThreadHTML
      && type == .richText
      && !RichTextCardRenderingPolicy.rendersListCardsAsPlainText
      && clipRecord.richTextFormat == .html
      && RichTextCardPayloadResolver.cachedPayload(for: clipRecord) == nil
    let rtfRecord = shouldPrepareRTF ? clipRecord : nil
    let htmlRecord = shouldPrepareHTML ? clipRecord : nil

    if imageWork != nil || linkPreviewWork != nil || faviconPath != nil
      || linkFaviconDataWork != nil || videoThumbnailWork != nil || !fileRequests.isEmpty
    {
      await Task.detached(priority: .userInitiated) {
        if let work = imageWork {
          _ = ImageRenderCache.shared.image(
            forKey: work.key,
            data: work.data,
            maxPixelSize: work.maxPixelSize
          )
        }
        if let work = linkPreviewWork {
          _ = ImageRenderCache.shared.image(
            forKey: work.key,
            data: work.data,
            maxPixelSize: work.maxPixelSize
          )
        }
        if let faviconPath {
          _ = LinkFaviconFileStorage.shared.loadFavicon(path: faviconPath)
        }
        if let work = linkFaviconDataWork {
          _ = ImageRenderCache.shared.image(
            forKey: work.key,
            data: work.data,
            maxPixelSize: work.maxPixelSize
          )
        }
        if let work = videoThumbnailWork {
          _ = ImageRenderCache.shared.image(
            forKey: work.key,
            data: work.data,
            maxPixelSize: work.maxPixelSize
          )
        }
        for request in fileRequests {
          _ = FileIconProvider.finderIcon(forPath: request.path, size: request.size)
        }
      }.value
    }

    if let rtfRecord {
      await RichTextCardPayloadResolver.preparePayloadAsync(for: rtfRecord)
    }
    if let htmlRecord {
      _ = RichTextCardPayloadResolver.payload(for: htmlRecord)
    }
  }

  func cancelPrefetchImages(for clipRecord: ClipRecord) {
    switch clipRecord.type {
    case .image:
      ImageRenderCache.shared.cancelPrefetches(
        forKeys: [AppKitCardImageCacheKey.imageThumbnail(for: clipRecord)]
      )
    case .link:
      var keys = [
        AppKitCardImageCacheKey.linkPreview(for: clipRecord),
        AppKitCardImageCacheKey.linkFavicon(for: clipRecord),
      ]
      if let path = clipRecord.linkFaviconFilePath {
        keys.append("link-favicon-file:\(path)")
      }
      ImageRenderCache.shared.cancelPrefetches(forKeys: keys)
    default:
      break
    }
  }

  func prefetchImages(for clipRecord: ClipRecord) {
    if let bundleId = clipRecord.sourceAppBundleId, !bundleId.isEmpty {
      AppIconProvider.prefetchIcon(forBundleId: bundleId)
    }

    switch clipRecord.type {
    case .image:
      guard let data = clipRecord.imageThumbnail else { return }
      ImageRenderCache.shared.prefetchImage(
        forKey: AppKitCardImageCacheKey.imageThumbnail(for: clipRecord),
        data: data,
        maxPixelSize: AppKitCardImageLimits.cardMediaMaxPixelSize
      )
    case .link:
      if let data = clipRecord.linkImage {
        ImageRenderCache.shared.prefetchImage(
          forKey: AppKitCardImageCacheKey.linkPreview(for: clipRecord),
          data: data,
          maxPixelSize: AppKitCardImageLimits.cardMediaMaxPixelSize
        )
      }
      if let path = clipRecord.linkFaviconFilePath {
        LinkFaviconFileStorage.shared.prefetchFavicon(path: path)
      } else if let data = clipRecord.linkFavicon {
        ImageRenderCache.shared.prefetchImage(
          forKey: AppKitCardImageCacheKey.linkFavicon(for: clipRecord),
          data: data,
          maxPixelSize: AppKitCardImageLimits.faviconMaxPixelSize
        )
      }
    case .video:
      if let file = clipRecord.files?.first {
        FileIconProvider.prefetchFinderIcon(forPath: file.path, size: 72)
        if let data = VideoThumbnailCache.thumbnail(for: file) {
          ImageRenderCache.shared.prefetchImage(
            forKey: AppKitCardImageCacheKey.videoThumbnail(
              fileID: file.id,
              renderRevision: clipRecord.renderRevision ?? 0,
              data: data
            ),
            data: data,
            maxPixelSize: AppKitCardImageLimits.cardMediaMaxPixelSize
          )
        }
      }
    case .files:
      let files = clipRecord.files ?? []
      if files.count == 1, let file = files.first {
        FileIconProvider.prefetchFinderIcon(forPath: file.path, size: 72)
      } else {
        for file in files.prefix(6) {
          FileIconProvider.prefetchFinderIcon(forPath: file.path, size: 24)
        }
      }
    case .richText:
      if !RichTextCardRenderingPolicy.rendersListCardsAsPlainText {
        RichTextCardPayloadResolver.prefetchPayload(for: clipRecord)
      }
    case .color, .text:
      return
    }
  }

  private final class SnapshotBox {
    let snapshot: AppKitClipRecordCardSnapshot

    init(snapshot: AppKitClipRecordCardSnapshot) {
      self.snapshot = snapshot
    }
  }
}

struct AppKitClipRecordCardSnapshotFingerprint: Equatable {
  let cacheKey: String

  init(
    clipRecord: ClipRecord,
    colorScheme: ColorScheme,
    renderRichTextCardsAsPlainText: Bool,
    videoThumbnail: Data?,
    videoMetadata: VideoFileMetadata?
  ) {
    let transientVideoRevision: String
    if clipRecord.type == .video {
      transientVideoRevision = [
        Self.smallDataSignature(videoThumbnail),
        videoMetadata?.encoded ?? "",
      ].joined(separator: ":")
    } else {
      transientVideoRevision = ""
    }

    cacheKey = [
      clipRecord.id.uuidString,
      clipRecord.type.rawValue,
      "\(clipRecord.renderRevision ?? 0)",
      colorScheme == .light ? "light" : "dark",
      renderRichTextCardsAsPlainText ? "plain-rich-text" : "rich-text",
      L10n.shared.effectiveLanguage,
      transientVideoRevision,
    ].joined(separator: "\u{1F}")
  }

  private static func smallDataSignature(_ data: Data?) -> String {
    guard let data else {
      return "nil"
    }

    let prefix = Data(data.prefix(8)).base64EncodedString()
    let suffix = Data(data.suffix(8)).base64EncodedString()
    return "\(data.count):\(prefix):\(suffix)"
  }
}

private struct AppKitCardBottomSnapshot {
  let sourceAppBundleId: String?
  let title: String
  let createdAt: Date
  let extraInfo: String?

  init(clipRecord: ClipRecord, title: String, extraInfo: String? = nil) {
    self.sourceAppBundleId = clipRecord.sourceAppBundleId
    self.title = title
    self.createdAt = clipRecord.createdAt
    self.extraInfo = extraInfo
  }
}

private enum AppKitCardContentSnapshot {
  case text(text: String, isMonospaced: Bool)
  case image(image: NSImage?, imageSize: CGSize?, failedText: String, isLoading: Bool)
  case link(title: String, subtitle: String, favicon: NSImage?, preview: NSImage?)
  case richText(payload: RichTextCardPayload?, fallbackText: String, isMonospaced: Bool)
  case color(displayText: String, color: NSColor, fingerprint: [Int])
  case video(pathPrefix: String, filename: String, icon: NSImage, thumbnail: NSImage?, duration: String)
  case singleFile(pathPrefix: String, filename: String, icon: NSImage)
  case multipleFiles([AppKitMultipleFileSnapshot])
  case emptyFiles(text: String)

  fileprivate var estimatedCacheCost: Int {
    func imageCost(_ image: NSImage?) -> Int {
      image.map(ImageCacheCost.decodedBytes(for:)) ?? 0
    }

    switch self {
    case .text(let text, _):
      return text.utf8.count * 2
    case .image(let image, _, let failedText, _):
      return imageCost(image) + failedText.utf8.count * 2
    case .link(let title, let subtitle, let favicon, let preview):
      return (title.utf8.count + subtitle.utf8.count) * 2
        + imageCost(favicon) + imageCost(preview)
    case .richText(let payload, let fallbackText, _):
      return (payload?.attributedString.length ?? 0) * 8 + fallbackText.utf8.count * 2
    case .color(let displayText, _, _):
      return displayText.utf8.count * 2
    case .video(let pathPrefix, let filename, let icon, let thumbnail, let duration):
      return (pathPrefix.utf8.count + filename.utf8.count + duration.utf8.count) * 2
        + imageCost(icon) + imageCost(thumbnail)
    case .singleFile(let pathPrefix, let filename, let icon):
      return (pathPrefix.utf8.count + filename.utf8.count) * 2 + imageCost(icon)
    case .multipleFiles(let files):
      return files.reduce(0) { result, file in
        result + (file.filename.utf8.count + file.detail.utf8.count) * 2
          + imageCost(file.icon)
      }
    case .emptyFiles(let text):
      return text.utf8.count * 2
    }
  }

  fileprivate var reuseKind: ReuseKind {
    switch self {
    case .text:
      return .plainText
    case .richText(let payload, _, _):
      return payload == nil ? .plainText : .richText
    case .image:
      return .image
    case .link:
      return .link
    case .color:
      return .color
    case .video:
      return .video
    case .singleFile:
      return .singleFile
    case .multipleFiles:
      return .multipleFiles
    case .emptyFiles:
      return .emptyFiles
    }
  }

  fileprivate enum ReuseKind: Equatable {
    case plainText
    case richText
    case image
    case link
    case color
    case video
    case singleFile
    case multipleFiles
    case emptyFiles
  }
}

private struct AppKitMultipleFileSnapshot {
  let filename: String
  let detail: String
  let icon: NSImage
}

private enum AppKitCardMetrics {
  static let cornerRadius: CGFloat = 20
  static let previewHeight = CardPreviewLayout.contentHeight
}

private enum AppKitCardPerformanceSignposts {
  private static let log = OSLog(
    subsystem: Bundle.main.bundleIdentifier ?? "com.0xtangerine.kumu",
    category: "MainWindowCard"
  )

  static func snapshotHit() {
    os_signpost(.event, log: log, name: "card_snapshot_hit")
  }

  static func snapshotMiss() {
    os_signpost(.event, log: log, name: "card_snapshot_miss")
  }

  static func contentRebuild() {
    os_signpost(.event, log: log, name: "card_content_rebuild")
  }
}

final class AppKitClipRecordCardNSView: NSView {
  override var isFlipped: Bool { true }

  private let contentContainer = AppKitCardContentContainerView()
  private let footerView = AppKitCardFooterView()
  private var snapshot: AppKitClipRecordCardSnapshot?
  private var isSelected = false
  private var reusablePlainTextLabel: NSTextField?
  private var reusableRichTextView: NSTextView?
  private var reusableEmptyFilesLabel: NSTextField?
  private var reusableImageMosaicView: MosaicBackgroundNSView?
  private var reusableImageDrawingView: CardImageDrawingView?

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    frame.size = UISizes.CardSize
    wantsLayer = true
    addSubview(contentContainer)
    addSubview(footerView)
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    frame.size = UISizes.CardSize
    wantsLayer = true
    addSubview(contentContainer)
    addSubview(footerView)
  }

  override func layout() {
    super.layout()
    contentContainer.frame = CGRect(
      x: 0,
      y: 0,
      width: bounds.width,
      height: AppKitCardMetrics.previewHeight
    )
    footerView.frame = CGRect(
      x: 0,
      y: bounds.height - UISizes.CardBottomViewHeight,
      width: bounds.width,
      height: UISizes.CardBottomViewHeight
    )
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    nil
  }

  func configure(snapshot: AppKitClipRecordCardSnapshot, isSelected: Bool) {
    let previousSnapshot = self.snapshot
    let previousFingerprint = previousSnapshot?.fingerprint
    let needsContentRebuild =
      previousFingerprint != snapshot.fingerprint
      || previousSnapshot?.hasPendingAsyncResources != snapshot.hasPendingAsyncResources
    let colorSchemeChanged = previousSnapshot?.colorScheme != snapshot.colorScheme
    let needsLayerUpdate = needsContentRebuild || self.isSelected != isSelected

    self.snapshot = snapshot
    self.isSelected = isSelected
    if frame.size != UISizes.CardSize {
      frame.size = UISizes.CardSize
    }
    if colorSchemeChanged {
      appearance = NSAppearance(named: snapshot.colorScheme == .light ? .aqua : .darkAqua)
    }
    if needsLayerUpdate {
      configureLayer(for: snapshot, isSelected: isSelected)
    }
    if needsContentRebuild {
      if previousSnapshot?.content.reuseKind == snapshot.content.reuseKind,
        updateReusableContent(snapshot.content, colorScheme: snapshot.colorScheme)
      {
        // The stable content hierarchy was updated in place.
      } else {
        rebuildContentSubviews()
      }
      if previousFingerprint != snapshot.fingerprint {
        footerView.configureStaticContent(snapshot.bottom)
      }
    }
    footerView.updateRelativeDate(snapshot.bottom?.createdAt)
  }

  func refreshRelativeDate() {
    footerView.updateRelativeDate(snapshot?.bottom?.createdAt)
  }

  private func configureLayer(
    for snapshot: AppKitClipRecordCardSnapshot,
    isSelected: Bool
  ) {
    guard let layer else { return }
    layer.cornerRadius = AppKitCardMetrics.cornerRadius
    layer.cornerCurve = .continuous
    layer.masksToBounds = true
    layer.backgroundColor = cardBackgroundColor(for: snapshot.colorScheme).cgColor
    layer.shadowColor = nil
    layer.shadowOpacity = 0
    layer.shadowRadius = 0
    layer.shadowOffset = .zero
    layer.shadowPath = nil
    layer.borderWidth = 2
    layer.borderColor = (isSelected ? NSColor.controlAccentColor : .clear).cgColor
  }

  private func rebuildContentSubviews() {
    AppKitCardPerformanceSignposts.contentRebuild()
    contentContainer.subviews.forEach { $0.removeFromSuperview() }
    reusablePlainTextLabel = nil
    reusableRichTextView = nil
    reusableEmptyFilesLabel = nil
    reusableImageMosaicView = nil
    reusableImageDrawingView = nil

    guard let snapshot else {
      return
    }

    addContent(snapshot.content, colorScheme: snapshot.colorScheme)
  }

  private func updateReusableContent(
    _ content: AppKitCardContentSnapshot,
    colorScheme: ColorScheme
  ) -> Bool {
    switch content {
    case .text(let text, let isMonospaced):
      return updatePlainTextContent(text, isMonospaced: isMonospaced)
    case .richText(let payload, let fallbackText, let isMonospaced):
      if let payload, let reusableRichTextView {
        configureRichTextView(reusableRichTextView, payload: payload, colorScheme: colorScheme)
        return true
      }
      guard payload == nil else {
        return false
      }
      return updatePlainTextContent(fallbackText, isMonospaced: isMonospaced)
    case .image(let image, let imageSize, _, let isLoading):
      guard let reusableImageMosaicView, let reusableImageDrawingView else {
        return false
      }
      if image == nil && !isLoading {
        return false
      }
      reusableImageMosaicView.update(colorScheme: colorScheme)
      if let image {
        let area = reusableImageDrawingView.frame
        let shouldScaleDown =
          (imageSize?.width ?? image.size.width) > area.width
          || (imageSize?.height ?? image.size.height) > area.height
        reusableImageDrawingView.configure(image: image, mode: shouldScaleDown ? .aspectFit : .center)
        reusableImageDrawingView.isHidden = false
      } else {
        reusableImageDrawingView.clearImage()
        reusableImageDrawingView.isHidden = true
      }
      return true
    case .emptyFiles(let text):
      guard let reusableEmptyFilesLabel else {
        return false
      }
      if reusableEmptyFilesLabel.stringValue != text {
        reusableEmptyFilesLabel.stringValue = text
      }
      return true
    case .link, .color, .video, .singleFile, .multipleFiles:
      return false
    }
  }

  private func updatePlainTextContent(_ text: String, isMonospaced: Bool) -> Bool {
    guard let reusablePlainTextLabel else {
      return false
    }
    if reusablePlainTextLabel.stringValue != text {
      reusablePlainTextLabel.stringValue = text
    }
    reusablePlainTextLabel.font = plainTextFont(isMonospaced: isMonospaced)
    return true
  }

  private func addContent(_ content: AppKitCardContentSnapshot, colorScheme: ColorScheme) {
    switch content {
    case .text(let text, let isMonospaced):
      addTextContent(text, isMonospaced: isMonospaced)
    case .image(let image, let imageSize, let failedText, let isLoading):
      addImageContent(
        image: image,
        imageSize: imageSize,
        failedText: failedText,
        isLoading: isLoading,
        colorScheme: colorScheme
      )
    case .link(let title, let subtitle, let favicon, let preview):
      addLinkContent(title: title, subtitle: subtitle, favicon: favicon, preview: preview, colorScheme: colorScheme)
    case .richText(let payload, let fallbackText, let isMonospaced):
      addRichTextContent(payload: payload, fallbackText: fallbackText, isMonospaced: isMonospaced, colorScheme: colorScheme)
    case .color(let displayText, let color, let fingerprint):
      addColorContent(displayText: displayText, color: color, fingerprint: fingerprint)
    case .video(let pathPrefix, let filename, let icon, let thumbnail, let duration):
      addVideoContent(pathPrefix: pathPrefix, filename: filename, icon: icon, thumbnail: thumbnail, duration: duration, colorScheme: colorScheme)
    case .singleFile(let pathPrefix, let filename, let icon):
      addSingleFileContent(pathPrefix: pathPrefix, filename: filename, icon: icon)
    case .multipleFiles(let files):
      addMultipleFilesContent(files)
    case .emptyFiles(let text):
      reusableEmptyFilesLabel = addLabel(
        text,
        frame: CGRect(x: 0, y: 0, width: UISizes.CardSize.width, height: 22),
        font: .systemFont(ofSize: NSFont.systemFontSize),
        textColor: .labelColor
      )
    }
  }

  private func addTextContent(_ text: String, isMonospaced: Bool) {
    reusablePlainTextLabel = addLabel(
      text,
      frame: CGRect(x: 10, y: 10, width: UISizes.CardContentWidth, height: AppKitCardMetrics.previewHeight - 10),
      font: plainTextFont(isMonospaced: isMonospaced),
      textColor: .labelColor,
      lineLimit: 0,
      lineBreakMode: .byClipping
    )
  }

  private func plainTextFont(isMonospaced: Bool) -> NSFont {
    isMonospaced
      ? .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
      : .systemFont(ofSize: NSFont.systemFontSize)
  }

  private func addImageContent(
    image: NSImage?,
    imageSize: CGSize?,
    failedText: String,
    isLoading: Bool,
    colorScheme: ColorScheme
  ) {
    let area = CGRect(x: 10, y: 10, width: UISizes.CardContentWidth, height: 164)
    if image == nil && !isLoading {
      let placeholder = RoundedFillView(
        frame: area,
        fillColor: NSColor.gray.withAlphaComponent(0.3),
        cornerRadius: 8
      )
      contentContainer.addSubview(placeholder)
      addLabel(
        failedText,
        frame: area,
        font: .systemFont(ofSize: NSFont.smallSystemFontSize),
        textColor: .gray,
        alignment: .center,
        lineLimit: 1
      )
      return
    }

    let mosaicView = MosaicBackgroundNSView(frame: area, colorScheme: colorScheme)
    contentContainer.addSubview(mosaicView)
    reusableImageMosaicView = mosaicView

    if let image {
      let shouldScaleDown =
        (imageSize?.width ?? image.size.width) > area.width
        || (imageSize?.height ?? image.size.height) > area.height
      let imageView = CardImageDrawingView(
        frame: area,
        image: image,
        mode: shouldScaleDown ? .aspectFit : .center
      )
      contentContainer.addSubview(imageView)
      reusableImageDrawingView = imageView
    } else {
      let imageView = CardImageDrawingView(frame: area, image: NSImage(), mode: .aspectFit)
      imageView.isHidden = true
      contentContainer.addSubview(imageView)
      reusableImageDrawingView = imageView
    }
  }

  private func addLinkContent(
    title: String,
    subtitle: String,
    favicon: NSImage?,
    preview: NSImage?,
    colorScheme: ColorScheme
  ) {
    var titleX: CGFloat = 10
    if let favicon {
      let faviconView = RoundedImageContainerView(
        frame: CGRect(x: 10, y: 9, width: 14, height: 14),
        image: favicon,
        mode: .aspectFill,
        cornerRadius: 3.5
      )
      contentContainer.addSubview(faviconView)
      titleX = 28
    }

    addLabel(
      title,
      frame: CGRect(x: titleX, y: 7, width: 238 - titleX, height: 18),
      font: .systemFont(ofSize: 13, weight: .medium),
      textColor: .labelColor,
      lineLimit: 1
    )
    addLabel(
      subtitle,
      frame: CGRect(x: 10, y: 25, width: UISizes.CardContentWidth, height: 12),
      font: .systemFont(ofSize: 10, weight: .medium),
      textColor: .secondaryLabelColor,
      lineLimit: 1
    )

    let previewFrame = CGRect(x: 10, y: 42, width: UISizes.CardContentWidth, height: 132)
    if let preview {
      let previewView = RoundedImageContainerView(
        frame: previewFrame,
        image: preview,
        mode: .aspectFill,
        cornerRadius: 10,
        borderColor: previewBorderColor(for: colorScheme)
      )
      contentContainer.addSubview(previewView)
    } else {
      let placeholder = RoundedFillView(frame: previewFrame, fillColor: .white, cornerRadius: 10)
      contentContainer.addSubview(placeholder)
      if let globe = NSImage(systemSymbolName: "globe", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 24, weight: .medium))
      {
        let globeView = NSImageView(frame: CGRect(x: 112, y: 96, width: 24, height: 24))
        globeView.image = globe
        globeView.contentTintColor = NSColor(calibratedWhite: 0.75, alpha: 1)
        contentContainer.addSubview(globeView)
      }
    }
  }

  private func addRichTextContent(
    payload: RichTextCardPayload?,
    fallbackText: String,
    isMonospaced: Bool,
    colorScheme: ColorScheme
  ) {
    guard let payload else {
      addTextContent(fallbackText, isMonospaced: isMonospaced)
      return
    }

    let textView = NSTextView(
      frame: CGRect(x: 0, y: 0, width: UISizes.CardSize.width, height: AppKitCardMetrics.previewHeight)
    )
    textView.minSize = NSSize(width: 0, height: AppKitCardMetrics.previewHeight)
    textView.maxSize = NSSize(
      width: CGFloat.greatestFiniteMagnitude,
      height: CGFloat.greatestFiniteMagnitude
    )
    textView.isEditable = false
    textView.isSelectable = false
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.autoresizingMask = [.width, .height]
    textView.textContainer?.lineFragmentPadding = 0
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.heightTracksTextView = false
    configureRichTextView(textView, payload: payload, colorScheme: colorScheme)
    textView.textContainer?.containerSize = NSSize(
      width: max(UISizes.CardSize.width - 20, 0),
      height: CGFloat.greatestFiniteMagnitude
    )
    reusableRichTextView = textView
    contentContainer.addSubview(textView)
  }

  private func configureRichTextView(
    _ textView: NSTextView,
    payload: RichTextCardPayload,
    colorScheme: ColorScheme
  ) {
    textView.frame = CGRect(
      x: 0,
      y: 0,
      width: UISizes.CardSize.width,
      height: AppKitCardMetrics.previewHeight
    )
    textView.textStorage?.setAttributedString(payload.attributedString)
    textView.textContainerInset = NSSize(width: 10, height: 10)
    textView.textContainer?.containerSize = NSSize(
      width: max(UISizes.CardSize.width - 20, 0),
      height: CGFloat.greatestFiniteMagnitude
    )
    textView.drawsBackground = payload.backgroundColor != nil
    textView.backgroundColor = payload.backgroundColor ?? .clear
    textView.appearance = (payload.internalColorScheme ?? colorScheme).nsAppearance
    textView.setBoundsOrigin(.zero)
  }

  private func addColorContent(displayText: String, color: NSColor, fingerprint: [Int]) {
    let pill = AppKitPillTextView(
      text: displayText,
      font: .systemFont(ofSize: 12, weight: .medium),
      textColor: .labelColor,
      fillColor: .windowBackgroundColor
    )
    let pillSize = pill.fittingSize
    pill.frame = CGRect(
      x: 10,
      y: 10,
      width: min(pillSize.width, UISizes.CardContentWidth),
      height: pillSize.height
    )
    contentContainer.addSubview(pill)

    let size: CGFloat = 124
    let padding: CGFloat = 10
    let first = AppKitVariableRoundedColorView(
      frame: CGRect(x: padding, y: 42, width: size, height: size),
      color: color,
      radii: (
        topLeft: fingerprint[safe: 0] == 1 ? size : padding,
        topRight: fingerprint[safe: 1] == 1 ? size : padding,
        bottomLeft: fingerprint[safe: 2] == 1 ? size : padding,
        bottomRight: fingerprint[safe: 3] == 1 ? size : padding
      )
    )
    contentContainer.addSubview(first)

    let second = AppKitVariableRoundedColorView(
      frame: CGRect(x: UISizes.CardSize.width - size - padding, y: 42, width: size, height: size),
      color: color,
      radii: (
        topLeft: fingerprint[safe: 4] == 1 ? size : padding,
        topRight: fingerprint[safe: 5] == 1 ? size : padding,
        bottomLeft: fingerprint[safe: 6] == 1 ? size : padding,
        bottomRight: fingerprint[safe: 7] == 1 ? size : padding
      )
    )
    contentContainer.addSubview(second)
  }

  private func addVideoContent(
    pathPrefix: String,
    filename: String,
    icon: NSImage,
    thumbnail: NSImage?,
    duration: String,
    colorScheme: ColorScheme
  ) {
    addFilePathTitle(pathPrefix: pathPrefix, filename: filename, y: 8, lineLimit: 2)

    if let thumbnail {
      let coverFrame = CGRect(x: 10, y: 39, width: UISizes.CardContentWidth, height: 128)
      let cover = RoundedImageContainerView(
        frame: coverFrame,
        image: thumbnail,
        mode: .aspectFill,
        cornerRadius: 10,
        borderColor: previewBorderColor(for: colorScheme)
      )
      contentContainer.addSubview(cover)
      contentContainer.addSubview(
        VideoDurationBadgeView(
          frame: CGRect(x: 166, y: 139, width: 68, height: 24),
          duration: duration
        )
      )
    } else {
      let iconView = CardImageDrawingView(
        frame: CGRect(x: (UISizes.CardSize.width - 72) / 2, y: 55, width: 72, height: 72),
        image: icon,
        mode: .aspectFit
      )
      contentContainer.addSubview(iconView)
    }
  }

  private func addSingleFileContent(pathPrefix: String, filename: String, icon: NSImage) {
    addFilePathTitle(pathPrefix: pathPrefix, filename: filename, y: 10, lineLimit: 3)
    let iconView = CardImageDrawingView(
      frame: CGRect(x: (UISizes.CardSize.width - 72) / 2, y: 79, width: 72, height: 72),
      image: icon,
      mode: .aspectFit
    )
    contentContainer.addSubview(iconView)
  }

  private func addMultipleFilesContent(_ files: [AppKitMultipleFileSnapshot]) {
    var y: CGFloat = 10
    for file in files {
      guard y < AppKitCardMetrics.previewHeight else {
        break
      }

      let iconView = CardImageDrawingView(
        frame: CGRect(x: 10, y: y, width: 24, height: 24),
        image: file.icon,
        mode: .aspectFit
      )
      contentContainer.addSubview(iconView)
      addLabel(
        file.filename,
        frame: CGRect(x: 39, y: y - 1, width: UISizes.CardSize.width - 49, height: 15),
        font: .systemFont(ofSize: 12, weight: .medium),
        textColor: .labelColor,
        lineLimit: 1
      )
      addLabel(
        file.detail,
        frame: CGRect(x: 39, y: y + 13, width: UISizes.CardSize.width - 49, height: 11),
        font: .systemFont(ofSize: 9, weight: .medium),
        textColor: .secondaryLabelColor,
        lineLimit: 1
      )
      y += 32
    }
  }

  private func addFilePathTitle(
    pathPrefix: String,
    filename: String,
    y: CGFloat,
    lineLimit: Int
  ) {
    let style = AppKitFilePathTitleStyle()
    let attributedTitle = AppKitFilePathTitleRenderer.attributedTitle(
      pathPrefix: pathPrefix,
      filename: filename,
      width: UISizes.CardContentWidth,
      lineLimit: lineLimit,
      style: style
    )
    addAttributedLabel(
      attributedTitle,
      frame: CGRect(x: 10, y: y, width: UISizes.CardContentWidth, height: CGFloat(lineLimit) * 18),
      lineLimit: lineLimit
    )
  }

  @discardableResult
  private func addLabel(
    _ text: String,
    frame: CGRect,
    font: NSFont,
    textColor: NSColor,
    alignment: NSTextAlignment = .left,
    lineLimit: Int = 0,
    lineBreakMode: NSLineBreakMode = .byTruncatingTail
  ) -> NSTextField {
    let label = NSTextField(labelWithString: text)
    label.frame = frame
    label.font = font
    label.textColor = textColor
    label.alignment = alignment
    label.maximumNumberOfLines = lineLimit
    label.lineBreakMode = lineBreakMode
    label.cell?.wraps = lineLimit != 1
    label.cell?.isScrollable = false
    label.isSelectable = false
    contentContainer.addSubview(label)
    return label
  }

  @discardableResult
  private func addAttributedLabel(
    _ attributedString: NSAttributedString,
    frame: CGRect,
    lineLimit: Int
  ) -> NSTextField {
    let label = NSTextField(labelWithAttributedString: attributedString)
    label.frame = frame
    label.maximumNumberOfLines = lineLimit
    label.lineBreakMode = .byTruncatingTail
    label.cell?.wraps = lineLimit != 1
    label.cell?.isScrollable = false
    label.isSelectable = false
    contentContainer.addSubview(label)
    return label
  }

  private func cardBackgroundColor(for colorScheme: ColorScheme) -> NSColor {
    if colorScheme == .light {
      return NSColor.white.withAlphaComponent(0.75)
    }
    return NSColor.black.withAlphaComponent(0.3)
  }

  private func previewBorderColor(for colorScheme: ColorScheme) -> NSColor {
    if colorScheme == .light {
      return NSColor.white.withAlphaComponent(0.8)
    }
    return NSColor.white.withAlphaComponent(0.1)
  }
}

private final class AppKitCardContentContainerView: NSView {
  override var isFlipped: Bool { true }
}

private final class AppKitCardFooterView: NSView {
  override var isFlipped: Bool { true }

  private let iconView = CardImageDrawingView(
    frame: CGRect(x: 7, y: 7, width: 36, height: 36),
    image: NSImage(),
    mode: .aspectFit
  )
  private let fallbackIconView = NSImageView(frame: CGRect(x: 7, y: 7, width: 36, height: 36))
  private let titleLabel = NSTextField(labelWithString: "")
  private let relativeDateLabel = NSTextField(labelWithString: "")
  private let extraInfoLabel = NSTextField(labelWithString: "")
  private var iconLoadGeneration: UInt64 = 0
  private var iconLoadTask: Task<Void, Never>?

  deinit {
    iconLoadTask?.cancel()
  }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)

    let textX: CGFloat = 47
    let textWidth = UISizes.CardSize.width - textX - 10
    configureLabel(
      titleLabel,
      frame: CGRect(x: textX, y: 8, width: textWidth, height: 18),
      font: .systemFont(ofSize: 14, weight: .medium),
      textColor: .labelColor,
      alignment: .left
    )
    configureLabel(
      relativeDateLabel,
      frame: CGRect(x: textX, y: 29, width: textWidth, height: 12),
      font: .systemFont(ofSize: 10, weight: .medium),
      textColor: .secondaryLabelColor,
      alignment: .left
    )
    configureLabel(
      extraInfoLabel,
      frame: CGRect(x: textX, y: 29, width: textWidth, height: 12),
      font: .systemFont(ofSize: 10, weight: .medium),
      textColor: .secondaryLabelColor,
      alignment: .right
    )

    fallbackIconView.image = NSImage(
      systemSymbolName: "questionmark.circle",
      accessibilityDescription: nil
    )
    fallbackIconView.contentTintColor = .labelColor
    fallbackIconView.imageScaling = .scaleProportionallyUpOrDown

    addSubview(iconView)
    addSubview(fallbackIconView)
    addSubview(titleLabel)
    addSubview(relativeDateLabel)
    addSubview(extraInfoLabel)
    isHidden = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configureStaticContent(_ bottom: AppKitCardBottomSnapshot?) {
    iconLoadGeneration &+= 1
    iconLoadTask?.cancel()
    iconLoadTask = nil

    guard let bottom else {
      isHidden = true
      return
    }

    isHidden = false
    if let bundleId = bottom.sourceAppBundleId, !bundleId.isEmpty {
      if let cachedIcon = AppIconProvider.cachedIcon(forBundleId: bundleId) {
        iconView.configure(image: cachedIcon, mode: .aspectFit)
        iconView.isHidden = false
        fallbackIconView.isHidden = true
      } else if AppIconProvider.hasMissingCacheEntry(forBundleId: bundleId) {
        iconView.isHidden = true
        fallbackIconView.isHidden = false
      } else {
        iconView.isHidden = true
        fallbackIconView.isHidden = false
        let generation = iconLoadGeneration
        iconLoadTask = Task { @MainActor [weak self] in
          let loadedIcon = await Task.detached(priority: .userInitiated) {
            AppIconProvider.icon(forBundleId: bundleId)
          }.value
          guard let self, !Task.isCancelled, self.iconLoadGeneration == generation else {
            return
          }
          if let loadedIcon {
            self.iconView.configure(image: loadedIcon, mode: .aspectFit)
            self.iconView.isHidden = false
            self.fallbackIconView.isHidden = true
          }
        }
      }
    } else {
      iconView.isHidden = true
      fallbackIconView.isHidden = false
    }

    if titleLabel.stringValue != bottom.title {
      titleLabel.stringValue = bottom.title
    }
    extraInfoLabel.stringValue = bottom.extraInfo ?? ""
    extraInfoLabel.isHidden = bottom.extraInfo == nil
  }

  func updateRelativeDate(_ createdAt: Date?) {
    guard !isHidden, let createdAt else {
      return
    }

    let relativeDate = createdAt.relativeDescription()
    if relativeDateLabel.stringValue != relativeDate {
      relativeDateLabel.stringValue = relativeDate
    }
  }

  private func configureLabel(
    _ label: NSTextField,
    frame: CGRect,
    font: NSFont,
    textColor: NSColor,
    alignment: NSTextAlignment
  ) {
    label.frame = frame
    label.font = font
    label.textColor = textColor
    label.alignment = alignment
    label.maximumNumberOfLines = 1
    label.lineBreakMode = .byTruncatingTail
    label.cell?.wraps = false
    label.cell?.isScrollable = false
    label.isSelectable = false
  }
}

private final class MosaicBackgroundNSView: NSView {
  override var isFlipped: Bool { true }

  private static let lightPatternColor = makePatternColor(
    fillColor: NSColor.black.withAlphaComponent(0.06)
  )
  private static let darkPatternColor = makePatternColor(
    fillColor: NSColor.white.withAlphaComponent(0.06)
  )

  private var patternColor: NSColor

  init(frame frameRect: NSRect, colorScheme: ColorScheme) {
    patternColor = colorScheme == .light ? Self.lightPatternColor : Self.darkPatternColor
    super.init(frame: frameRect)
  }

  required init?(coder: NSCoder) {
    patternColor = Self.lightPatternColor
    super.init(coder: coder)
  }

  func update(colorScheme: ColorScheme) {
    let target = colorScheme == .light ? Self.lightPatternColor : Self.darkPatternColor
    if patternColor !== target {
      patternColor = target
      needsDisplay = true
    }
  }

  override func draw(_ dirtyRect: NSRect) {
    patternColor.setFill()
    dirtyRect.fill()
  }

  private static func makePatternColor(fillColor: NSColor) -> NSColor {
    let squareSize: CGFloat = 4
    let tileSize = NSSize(width: squareSize * 2, height: squareSize * 2)
    let tileImage = NSImage(size: tileSize, flipped: true) { _ in
      fillColor.setFill()
      NSRect(x: squareSize, y: 0, width: squareSize, height: squareSize).fill()
      NSRect(x: 0, y: squareSize, width: squareSize, height: squareSize).fill()
      return true
    }
    return NSColor(patternImage: tileImage)
  }
}

private final class RoundedFillView: NSView {
  override var isFlipped: Bool { true }

  private let fillColor: NSColor
  private let cornerRadius: CGFloat

  init(frame frameRect: NSRect, fillColor: NSColor, cornerRadius: CGFloat) {
    self.fillColor = fillColor
    self.cornerRadius = cornerRadius
    super.init(frame: frameRect)
  }

  required init?(coder: NSCoder) {
    fillColor = .clear
    cornerRadius = 0
    super.init(coder: coder)
  }

  override func draw(_ dirtyRect: NSRect) {
    fillColor.setFill()
    NSBezierPath(roundedRect: bounds, xRadius: cornerRadius, yRadius: cornerRadius).fill()
  }
}

private final class RoundedImageContainerView: NSView {
  override var isFlipped: Bool { true }

  init(
    frame frameRect: NSRect,
    image: NSImage,
    mode: CardImageDrawingView.Mode,
    cornerRadius: CGFloat,
    borderColor: NSColor? = nil
  ) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer?.cornerRadius = cornerRadius
    layer?.cornerCurve = .continuous
    layer?.masksToBounds = true
    if let borderColor {
      layer?.borderWidth = 1
      layer?.borderColor = borderColor.cgColor
    }
    let imageView = CardImageDrawingView(frame: bounds, image: image, mode: mode)
    imageView.autoresizingMask = [.width, .height]
    addSubview(imageView)
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
  }
}

private final class CardImageDrawingView: NSView {
  enum Mode {
    case center
    case aspectFit
    case aspectFill
  }

  override var isFlipped: Bool { true }

  private var image: NSImage
  private var mode: Mode

  init(frame frameRect: NSRect, image: NSImage, mode: Mode) {
    self.image = image
    self.mode = mode
    super.init(frame: frameRect)
    wantsLayer = true
    layerContentsRedrawPolicy = .never
    applyLayerContents()
  }

  required init?(coder: NSCoder) {
    image = NSImage()
    mode = .aspectFit
    super.init(coder: coder)
    wantsLayer = true
    layerContentsRedrawPolicy = .never
  }

  func configure(image: NSImage, mode: Mode) {
    self.image = image
    self.mode = mode
    applyLayerContents()
  }

  func clearImage() {
    image = NSImage()
    layer?.contents = nil
  }

  private func applyLayerContents() {
    guard let layer else { return }
    layer.masksToBounds = true
    guard image.size.width > 0, image.size.height > 0,
      let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else {
      layer.contents = nil
      return
    }

    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.contents = cgImage
    switch mode {
    case .center:
      layer.contentsGravity = .center
      let scale =
        image.size.width > 0
        ? max(CGFloat(cgImage.width) / image.size.width, 1)
        : (window?.backingScaleFactor ?? 2)
      layer.contentsScale = scale
    case .aspectFit:
      layer.contentsGravity = .resizeAspect
    case .aspectFill:
      layer.contentsGravity = .resizeAspectFill
    }
    CATransaction.commit()
  }
}

private final class VideoDurationBadgeView: NSView {
  override var isFlipped: Bool { true }

  private let duration: String

  init(frame frameRect: NSRect, duration: String) {
    self.duration = duration
    super.init(frame: frameRect)
  }

  required init?(coder: NSCoder) {
    duration = "--:--"
    super.init(coder: coder)
  }

  override func draw(_ dirtyRect: NSRect) {
    NSColor.black.withAlphaComponent(0.4).setFill()
    NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
  }

  override func viewDidMoveToSuperview() {
    super.viewDidMoveToSuperview()

    if subviews.isEmpty {
      if let image = NSImage(systemSymbolName: "video", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 9, weight: .bold))
      {
        let icon = NSImageView(frame: CGRect(x: 6, y: 7, width: 10, height: 10))
        icon.image = image
        icon.contentTintColor = .white
        addSubview(icon)
      }

      let label = NSTextField(labelWithString: duration)
      label.frame = CGRect(x: 18, y: 5, width: bounds.width - 24, height: 12)
      label.font = .monospacedDigitSystemFont(ofSize: 9, weight: .semibold)
      label.textColor = .white
      label.maximumNumberOfLines = 1
      label.lineBreakMode = .byTruncatingTail
      addSubview(label)
    }
  }
}

private final class AppKitPillTextView: NSView {
  override var isFlipped: Bool { true }

  private let text: String
  private let font: NSFont
  private let textColor: NSColor
  private let fillColor: NSColor

  override var fittingSize: NSSize {
    let textWidth = (text as NSString).size(withAttributes: [.font: font]).width
    let lineHeight = font.ascender - font.descender + font.leading
    return NSSize(width: ceil(textWidth) + 16, height: ceil(lineHeight) + 8)
  }

  init(text: String, font: NSFont, textColor: NSColor, fillColor: NSColor) {
    self.text = text
    self.font = font
    self.textColor = textColor
    self.fillColor = fillColor
    super.init(frame: .zero)
  }

  required init?(coder: NSCoder) {
    text = ""
    font = .systemFont(ofSize: 12, weight: .medium)
    textColor = .labelColor
    fillColor = .windowBackgroundColor
    super.init(coder: coder)
  }

  override func draw(_ dirtyRect: NSRect) {
    fillColor.setFill()
    NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
    let attributes: [NSAttributedString.Key: Any] = [
      .font: font,
      .foregroundColor: textColor,
    ]
    let textSize = (text as NSString).size(withAttributes: attributes)
    (text as NSString).draw(
      in: CGRect(x: 8, y: (bounds.height - textSize.height) / 2, width: bounds.width - 16, height: textSize.height),
      withAttributes: attributes
    )
  }
}

private final class AppKitVariableRoundedColorView: NSView {
  typealias CornerRadii = (topLeft: CGFloat, topRight: CGFloat, bottomLeft: CGFloat, bottomRight: CGFloat)

  override var isFlipped: Bool { true }

  private let color: NSColor
  private let radii: CornerRadii

  init(frame frameRect: NSRect, color: NSColor, radii: CornerRadii) {
    self.color = color
    self.radii = radii
    super.init(frame: frameRect)
  }

  required init?(coder: NSCoder) {
    color = .clear
    radii = (0, 0, 0, 0)
    super.init(coder: coder)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let context = NSGraphicsContext.current?.cgContext else {
      return
    }

    context.setFillColor(color.cgColor)
    context.addPath(CGPath.kumuRoundedRect(bounds, radii: radii))
    context.fillPath()
  }
}

private struct AppKitFilePathTitleStyle {
  let pathFont = NSFont.systemFont(ofSize: 13, weight: .regular)
  let filenameFont = NSFont.systemFont(ofSize: 13, weight: .medium)
  let pathColor = NSColor.secondaryLabelColor
  let filenameColor = NSColor.labelColor
}

private enum AppKitFilePathTitleRenderer {
  private static let lineWidthSafetyPadding: CGFloat = 4
  private static let cache: NSCache<NSString, NSAttributedString> = {
    let cache = NSCache<NSString, NSAttributedString>()
    cache.countLimit = 256
    cache.totalCostLimit = 2 * 1024 * 1024
    return cache
  }()

  static func attributedTitle(
    pathPrefix: String,
    filename: String,
    width: CGFloat,
    lineLimit: Int,
    style: AppKitFilePathTitleStyle
  ) -> NSAttributedString {
    let cacheKey = [
      pathPrefix,
      filename,
      "\(width)",
      "\(lineLimit)",
    ].joined(separator: "\u{1F}") as NSString
    if let cached = cache.object(forKey: cacheKey) {
      return cached
    }

    let layout = layout(
      pathPrefix: pathPrefix,
      filename: filename,
      width: width,
      lineLimit: lineLimit,
      style: style
    )
    let attributedTitle: NSAttributedString
    switch layout {
    case .pathAndFilename(let path, let filename):
      attributedTitle = pathAndFilename(path: path, filename: filename, style: style)
    case .filenameOnly:
      attributedTitle = filenameText(filename, style: style)
    }
    cache.setObject(
      attributedTitle,
      forKey: cacheKey,
      cost: max(attributedTitle.length * 8, 1)
    )
    return attributedTitle
  }

  private enum Layout {
    case pathAndFilename(path: String, filename: String)
    case filenameOnly
  }

  private struct Candidate {
    let droppedCount: Int
    let singleLineWidth: CGFloat
  }

  private struct BreakCandidate {
    let offset: Int
    let distance: CGFloat
  }

  private static func layout(
    pathPrefix: String,
    filename: String,
    width: CGFloat,
    lineLimit: Int,
    style: AppKitFilePathTitleStyle
  ) -> Layout {
    let lineLimitHeight = sampleHeight(lineLimit: lineLimit, width: width, style: style)
    let filenameHeight = height(for: filenameText(filename, style: style), width: width)
    let fullTitleHeight = height(
      for: pathAndFilename(path: pathPrefix, filename: filename, style: style),
      width: width
    )
    let maxHeight = lineLimitHeight + 0.5

    if fullTitleHeight <= maxHeight {
      return .pathAndFilename(path: pathPrefix, filename: filename)
    }

    guard filenameHeight <= maxHeight else {
      return .filenameOnly
    }

    let maxLineWidth = max(width - lineWidthSafetyPadding, 0)
    let fittingCandidates = (0...pathPrefix.count).compactMap { droppedCount -> Candidate? in
      let path = pathDisplayText(pathPrefix, droppedCount: droppedCount)
      let singleLineWidth =
        textWidth(path, font: style.pathFont)
        + textWidth(filename, font: style.filenameFont)
      guard singleLineWidth <= maxLineWidth * CGFloat(lineLimit) + 0.5 else {
        return nil
      }
      return Candidate(droppedCount: droppedCount, singleLineWidth: singleLineWidth)
    }

    guard !fittingCandidates.isEmpty else {
      return .filenameOnly
    }

    let selectedCandidate = bestCandidate(from: fittingCandidates, titleWidth: maxLineWidth)
    let selectedPath = pathDisplayText(pathPrefix, droppedCount: selectedCandidate.droppedCount)
    guard
      let displayText = textWithLineBreaks(
        pathPrefix: selectedPath,
        filename: filename,
        totalWidth: selectedCandidate.singleLineWidth,
        maxLineWidth: maxLineWidth,
        lineLimit: lineLimit,
        style: style
      )
    else {
      return .filenameOnly
    }

    return .pathAndFilename(path: displayText.pathPrefix, filename: displayText.filename)
  }

  private static func bestCandidate(
    from candidates: [Candidate],
    titleWidth: CGFloat
  ) -> Candidate {
    let multiLineCandidates = candidates.filter { $0.singleLineWidth > titleWidth }
    let candidatePool = multiLineCandidates.isEmpty ? candidates : multiLineCandidates
    return candidatePool.max { lhs, rhs in
      if abs(lhs.singleLineWidth - rhs.singleLineWidth) > 0.5 {
        return lhs.singleLineWidth < rhs.singleLineWidth
      }
      return lhs.droppedCount > rhs.droppedCount
    } ?? candidates[0]
  }

  private static func textWithLineBreaks(
    pathPrefix: String,
    filename: String,
    totalWidth: CGFloat,
    maxLineWidth: CGFloat,
    lineLimit: Int,
    style: AppKitFilePathTitleStyle
  ) -> (pathPrefix: String, filename: String)? {
    guard totalWidth > maxLineWidth else {
      return (pathPrefix, filename)
    }
    guard lineLimit > 1 else {
      return (pathPrefix, filename)
    }
    guard
      let breakOffsets = bestBreakOffsets(
        pathPrefix: pathPrefix,
        filename: filename,
        totalWidth: totalWidth,
        maxLineWidth: maxLineWidth,
        lineLimit: lineLimit,
        style: style
      )
    else {
      return nil
    }

    var displayPath = pathPrefix
    var displayFilename = filename
    let pathCount = pathPrefix.count

    for breakOffset in breakOffsets.sorted(by: >) {
      if breakOffset <= pathCount {
        let breakIndex = displayPath.index(displayPath.startIndex, offsetBy: breakOffset)
        displayPath.insert("\n", at: breakIndex)
      } else {
        let filenameOffset = breakOffset - pathCount
        let breakIndex = displayFilename.index(displayFilename.startIndex, offsetBy: filenameOffset)
        displayFilename.insert("\n", at: breakIndex)
      }
    }

    return (displayPath, displayFilename)
  }

  private static func bestBreakOffsets(
    pathPrefix: String,
    filename: String,
    totalWidth: CGFloat,
    maxLineWidth: CGFloat,
    lineLimit: Int,
    style: AppKitFilePathTitleStyle
  ) -> [Int]? {
    let totalCount = pathPrefix.count + filename.count
    guard totalCount > 1 else {
      return nil
    }

    var breakOffsets: [Int] = []
    var startOffset = 0
    var startWidth: CGFloat = 0

    for lineIndex in 1..<lineLimit {
      guard totalWidth - startWidth > maxLineWidth + 0.5 else {
        break
      }

      let remainingLineCount = lineLimit - lineIndex
      let remainingCapacity = maxLineWidth * CGFloat(remainingLineCount)
      let candidates = ((startOffset + 1)..<totalCount).compactMap { offset -> BreakCandidate? in
        let width = prefixWidth(pathPrefix: pathPrefix, filename: filename, offset: offset, style: style)
        let lineWidth = width - startWidth
        let remainingWidth = totalWidth - width
        guard lineWidth <= maxLineWidth + 0.5, remainingWidth <= remainingCapacity + 0.5 else {
          return nil
        }
        return BreakCandidate(offset: offset, distance: maxLineWidth - lineWidth)
      }

      guard let selectedCandidate = candidates.min(by: { $0.distance < $1.distance }) else {
        return nil
      }

      breakOffsets.append(selectedCandidate.offset)
      startOffset = selectedCandidate.offset
      startWidth = prefixWidth(
        pathPrefix: pathPrefix,
        filename: filename,
        offset: selectedCandidate.offset,
        style: style
      )
    }

    guard totalWidth - startWidth <= maxLineWidth + 0.5 else {
      return nil
    }

    return breakOffsets
  }

  private static func prefixWidth(
    pathPrefix: String,
    filename: String,
    offset: Int,
    style: AppKitFilePathTitleStyle
  ) -> CGFloat {
    let pathCount = pathPrefix.count
    if offset <= pathCount {
      let endIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: offset)
      return textWidth(String(pathPrefix[..<endIndex]), font: style.pathFont)
    }

    let filenameOffset = offset - pathCount
    let endIndex = filename.index(filename.startIndex, offsetBy: filenameOffset)
    return textWidth(pathPrefix, font: style.pathFont)
      + textWidth(String(filename[..<endIndex]), font: style.filenameFont)
  }

  private static func pathAndFilename(
    path: String,
    filename: String,
    style: AppKitFilePathTitleStyle
  ) -> NSAttributedString {
    let result = NSMutableAttributedString()
    result.append(
      NSAttributedString(
        string: path,
        attributes: [.font: style.pathFont, .foregroundColor: style.pathColor]
      )
    )
    result.append(filenameText(filename, style: style))
    return result
  }

  private static func filenameText(
    _ filename: String,
    style: AppKitFilePathTitleStyle
  ) -> NSAttributedString {
    NSAttributedString(
      string: filename,
      attributes: [.font: style.filenameFont, .foregroundColor: style.filenameColor]
    )
  }

  private static func pathDisplayText(_ pathPrefix: String, droppedCount: Int) -> String {
    guard droppedCount > 0 else {
      return pathPrefix
    }

    let safeDroppedCount = min(droppedCount, pathPrefix.count)
    let startIndex = pathPrefix.index(pathPrefix.startIndex, offsetBy: safeDroppedCount)
    return "...\(String(pathPrefix[startIndex...]))"
  }

  private static func textWidth(_ text: String, font: NSFont) -> CGFloat {
    (text as NSString).size(withAttributes: [.font: font]).width
  }

  private static func height(for attributedString: NSAttributedString, width: CGFloat) -> CGFloat {
    let rect = attributedString.boundingRect(
      with: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude),
      options: [.usesLineFragmentOrigin, .usesFontLeading]
    )
    return ceil(rect.height)
  }

  private static func sampleHeight(
    lineLimit: Int,
    width: CGFloat,
    style: AppKitFilePathTitleStyle
  ) -> CGFloat {
    let sample = Array(repeating: "Ag", count: lineLimit).joined(separator: "\n")
    return max(
      height(for: filenameText(sample, style: style), width: width),
      height(
        for: NSAttributedString(
          string: sample,
          attributes: [.font: style.pathFont, .foregroundColor: style.pathColor]
        ),
        width: width
      )
    )
  }
}

private extension CGSize {
  func aspectFitRect(in bounds: CGRect) -> CGRect {
    guard width > 0, height > 0 else {
      return bounds
    }
    let scale = min(bounds.width / width, bounds.height / height)
    let fittedSize = CGSize(width: width * scale, height: height * scale)
    return CGRect(
      x: bounds.midX - fittedSize.width / 2,
      y: bounds.midY - fittedSize.height / 2,
      width: fittedSize.width,
      height: fittedSize.height
    )
  }

  func aspectFillRect(in bounds: CGRect) -> CGRect {
    guard width > 0, height > 0 else {
      return bounds
    }
    let scale = max(bounds.width / width, bounds.height / height)
    let filledSize = CGSize(width: width * scale, height: height * scale)
    return CGRect(
      x: bounds.midX - filledSize.width / 2,
      y: bounds.midY - filledSize.height / 2,
      width: filledSize.width,
      height: filledSize.height
    )
  }
}

private extension ColorScheme {
  var nsAppearance: NSAppearance? {
    NSAppearance(named: self == .light ? .aqua : .darkAqua)
  }
}

private extension Collection {
  subscript(safe index: Index) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}

private extension CGPath {
  static func kumuRoundedRect(
    _ rect: CGRect,
    radii: AppKitVariableRoundedColorView.CornerRadii
  ) -> CGPath {
    let tl = min(min(radii.topLeft, rect.height / 2), rect.width / 2)
    let tr = min(min(radii.topRight, rect.height / 2), rect.width / 2)
    let bl = min(min(radii.bottomLeft, rect.height / 2), rect.width / 2)
    let br = min(min(radii.bottomRight, rect.height / 2), rect.width / 2)
    let path = CGMutablePath()

    path.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
    path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
    path.addArc(
      center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr),
      radius: tr,
      startAngle: -.pi / 2,
      endAngle: 0,
      clockwise: false
    )
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
    path.addArc(
      center: CGPoint(x: rect.maxX - br, y: rect.maxY - br),
      radius: br,
      startAngle: 0,
      endAngle: .pi / 2,
      clockwise: false
    )
    path.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
    path.addArc(
      center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl),
      radius: bl,
      startAngle: .pi / 2,
      endAngle: .pi,
      clockwise: false
    )
    path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
    path.addArc(
      center: CGPoint(x: rect.minX + tl, y: rect.minY + tl),
      radius: tl,
      startAngle: .pi,
      endAngle: .pi * 1.5,
      clockwise: false
    )
    path.closeSubpath()

    return path
  }
}
