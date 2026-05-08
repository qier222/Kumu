import AppKit
import AVFoundation
import CoreMedia
import Logging

// MARK: - 展示数据

struct ClipRecordDetailPresentation {
  static func title(for record: ClipRecord) -> String {
    switch record.type {
    case .text:
      return L10n.shared["card.title_text"]
    case .richText:
      return L10n.shared["card.title_rich_text"]
    case .link:
      return L10n.shared["card.title_link"]
    case .image:
      return imageTitle(for: record)
    case .files:
      return filesTitle(for: record)
    case .video:
      return videoTitle(for: record)
    case .color:
      return L10n.shared["card.title_color"]
    }
  }

  private static func imageTitle(for record: ClipRecord) -> String {
    if let format = ClipRecordDetailFooterFormatter.imageFormat(for: record) {
      return String(format: L10n.shared["card.title_image_with_format"], format)
    }

    return L10n.shared["card.title_image"]
  }

  private static func filesTitle(for record: ClipRecord) -> String {
    let files = record.files ?? []
    if files.count > 1 {
      return String.localizedStringWithFormat(
        L10n.shared["card.title_files_with_count"],
        Int64(files.count)
      )
    }

    guard let file = files.first else {
      return L10n.shared["card.title_file"]
    }

    if file.isDirectory {
      return L10n.shared["card.title_folder"]
    }

    let fileExtension = FileUtils.fileExtension(of: FileUtils.normalizedFileURL(fromPath: file.path))
      .uppercased()

    guard !fileExtension.isEmpty else {
      return L10n.shared["card.title_file"]
    }

    return String(format: L10n.shared["card.title_file_with_format"], fileExtension)
  }

  private static func videoTitle(for record: ClipRecord) -> String {
    guard let file = record.files?.first else {
      return L10n.shared["card.title_video"]
    }

    let fileExtension = FileUtils.fileExtension(of: FileUtils.normalizedFileURL(fromPath: file.path))
      .uppercased()

    guard !fileExtension.isEmpty else {
      return L10n.shared["card.title_video"]
    }

    return "\(fileExtension) \(L10n.shared["card.title_video"])"
  }
}

struct ClipRecordDetailAction {
  let title: String
  let perform: () -> Void

  static func make(for record: ClipRecord) -> ClipRecordDetailAction? {
    switch record.type {
    case .link:
      guard let url = ClipRecordDetailURLResolver.webURL(from: record.text) else {
        return nil
      }

      let browserName = ClipRecordDetailWorkspace.defaultAppName(for: url, fallback: "Browser")
      return .init(title: "Open in \(browserName)") {
        ClipRecordDetailWorkspace.open(url)
      }
    case .files:
      let fileReferences = (record.files ?? []).map { ClipRecordDetailFileReference(file: $0) }
      guard !fileReferences.isEmpty else { return nil }
      return .init(title: "Reveal in Finder") {
        if ClipRecordDetailWorkspace.reveal(fileReferences) {
          Services.shared.mainWindowManager.hide(animated: false)
        }
      }
    case .image:
      guard let fileReference = ClipRecordDetailImageSource.originalFileReference(for: record) else {
        return nil
      }

      return .init(title: "Reveal in Finder") {
        if ClipRecordDetailWorkspace.reveal([fileReference]) {
          Services.shared.mainWindowManager.hide(animated: false)
        }
      }
    case .video:
      guard let file = record.files?.first else {
        return nil
      }

      let fileReference = ClipRecordDetailFileReference(file: file)
      let url = fileReference.normalizedURL
      let playerName = ClipRecordDetailWorkspace.defaultAppName(for: url, fallback: "Player")
      return .init(title: "Open in \(playerName)") {
        ClipRecordDetailWorkspace.open(fileReference)
      }
    case .text, .richText, .color:
      return nil
    }
  }
}

enum ClipRecordDetailFooterFormatter {
  static func textInfo(for text: String) -> [String] {
    let normalizedText = text.replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")
    let characterCount = normalizedText.count
    let wordCount = normalizedText.split(whereSeparator: \.isWhitespace).count
    let lineCount = normalizedText.isEmpty
      ? 0
      : normalizedText.split(separator: "\n", omittingEmptySubsequences: false).count

    return [
      "\(characterCount) characters",
      "\(wordCount) words",
      "\(lineCount) lines",
    ]
  }

  static func linkInfo(for text: String?) -> [String] {
    [text ?? ""]
  }

  static func imageFormat(for record: ClipRecord) -> String? {
    if let imageFormat = record.imageFormat {
      return imageFormat.rawValue.uppercased()
    }

    if let imageFilePath = record.imageFilePath {
      let fileExtension = FileUtils.fileExtension(
        of: FileUtils.normalizedFileURL(fromPath: imageFilePath)
      )
      if !fileExtension.isEmpty {
        return fileExtension.uppercased()
      }
    }

    return nil
  }

  static func filesInfo(for files: [FileRecord]) -> [String] {
    let sortedFiles = files.sorted { $0.createdAt < $1.createdAt }

    if sortedFiles.count == 1, let file = sortedFiles.first {
      return [
        file.path,
        DataSizeUtils.formatBytesToReadableSize(file.size),
      ]
    }

    let totalSize = sortedFiles.reduce(Int64(0)) { $0 + $1.size }
    return [
      "\(sortedFiles.count) files",
      DataSizeUtils.formatBytesToReadableSize(totalSize),
    ]
  }

  static func imageInfo(for record: ClipRecord) -> [[String]] {
    let format = imageFormat(for: record) ?? L10n.shared["card.title_image"]
    let resolution = resolution(width: record.imageWidth, height: record.imageHeight)

    guard let url = ClipRecordDetailImageSource.originalFileURL(for: record) else {
      return [[format, resolution]]
    }

    return [
      [format, resolution],
      [url.path],
    ]
  }

  static func videoInfo(
    for record: ClipRecord,
    metadata: ClipRecordDetailVideoMetadata?
  ) -> [String] {
    guard let file = record.files?.first else {
      return [L10n.shared["card.no_files"]]
    }

    let fallbackFormat = FileUtils.fileExtension(
      of: FileUtils.normalizedFileURL(fromPath: file.path)
    )
    .uppercased()
    let fileSizeText = DataSizeUtils.formatBytesToReadableSize(file.size)
    let duration = metadata?.duration ?? file.videoDuration
    let durationText = ClipRecordDetailDurationFormatter.string(from: duration)

    var items = [
      metadata?.format ?? (fallbackFormat.isEmpty ? L10n.shared["card.title_video"] : fallbackFormat),
      durationText,
    ]

    if let dimensions = metadata?.dimensions {
      items.append(dimensions)
    }

    if let frameRate = metadata?.frameRate {
      items.append(frameRate)
    }

    if let codec = metadata?.codec {
      items.append(codec)
    }

    items.append(fileSizeText)
    return items
  }

  static func colorInfo(for record: ClipRecord) -> [String] {
    let displayValue = colorDisplayValue(for: record)
    let format = record.colorFormat?.detailDisplayName
      ?? ColorUtils.getColorFormat(displayValue)
      ?? ColorUtils.getColorFormat(record.color ?? "")
      ?? L10n.shared["card.detail.format"]

    return displayValue.isEmpty ? [format] : [format, displayValue]
  }

  private static func resolution(width: Int?, height: Int?) -> String {
    guard let width, let height, width > 0, height > 0 else {
      return L10n.shared["card.detail.unknown"]
    }

    return "\(width)x\(height)"
  }

  private static func colorDisplayValue(for record: ClipRecord) -> String {
    for value in [record.text, record.color] {
      let trimmedValue = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if !trimmedValue.isEmpty {
        return trimmedValue
      }
    }

    return ""
  }
}

private extension ColorFormat {
  var detailDisplayName: String {
    switch self {
    case .hex:
      return "HEX"
    case .rgb:
      return "RGB"
    case .hsl:
      return "HSL"
    case .hwb:
      return "HWB"
    case .cmyk:
      return "CMYK"
    case .lab:
      return "Lab"
    case .lch:
      return "LCH"
    case .oklab:
      return "OKLab"
    case .oklch:
      return "OKLCH"
    }
  }
}

// MARK: - 视频元数据

struct ClipRecordDetailVideoFileSnapshot: Equatable, Sendable {
  let id: UUID
  let path: String
  let securityScopedBookmarkData: Data?
  let size: Int64
  let duration: TimeInterval?

  init(file: FileRecord) {
    id = file.id
    path = file.path
    securityScopedBookmarkData = file.securityScopedBookmarkData
    size = file.size
    duration = file.videoDuration
  }
}

struct ClipRecordDetailVideoMetadata: Sendable {
  let format: String?
  let duration: TimeInterval?
  let dimensions: String?
  let frameRate: String?
  let codec: String?
  let isPlayable: Bool
}

enum ClipRecordDetailVideoMetadataLoader {
  static func load(snapshot: ClipRecordDetailVideoFileSnapshot) async -> ClipRecordDetailVideoMetadata {
    let access = ClipRecordFileAccess.scopedURL(
      path: snapshot.path,
      bookmarkData: snapshot.securityScopedBookmarkData,
      purpose: "video-detail-metadata"
    )
    defer { access.stopAccessing() }

    let url = access.url
    let asset = AVURLAsset(url: url)
    let tracks = (try? await asset.loadTracks(withMediaType: .video)) ?? []
    let track = tracks.first

    let duration = await videoDuration(asset: asset, fallback: snapshot.duration)
    let format = videoFormat(for: url)
    let dimensions = await videoDimensions(track: track)
    let frameRate = await videoFrameRate(track: track)
    let codec = await videoCodec(track: track)
    let isPlayable = (try? await asset.load(.isPlayable)) ?? false

    return ClipRecordDetailVideoMetadata(
      format: format,
      duration: duration,
      dimensions: dimensions,
      frameRate: frameRate,
      codec: codec,
      isPlayable: isPlayable
    )
  }

  private static func videoDuration(
    asset: AVURLAsset,
    fallback: TimeInterval?
  ) async -> TimeInterval? {
    if let duration = try? await asset.load(.duration) {
      let seconds = duration.seconds
      if seconds.isFinite, seconds > 0 {
        return seconds
      }
    }

    return fallback
  }

  private static func videoFormat(for url: URL) -> String? {
    let fileExtension = FileUtils.fileExtension(of: url).uppercased()
    if !fileExtension.isEmpty {
      return fileExtension
    }

    let values = try? url.resourceValues(forKeys: [.contentTypeKey])
    return values?.contentType?.preferredFilenameExtension?.uppercased()
  }

  private static func videoDimensions(track: AVAssetTrack?) async -> String? {
    guard let track else { return nil }

    let naturalSize = (try? await track.load(.naturalSize)) ?? .zero
    let preferredTransform = (try? await track.load(.preferredTransform)) ?? .identity
    let transformedSize = naturalSize.applying(preferredTransform)
    let width = Int(abs(transformedSize.width).rounded())
    let height = Int(abs(transformedSize.height).rounded())

    guard width > 0, height > 0 else {
      return nil
    }

    return "\(width)x\(height)"
  }

  private static func videoFrameRate(track: AVAssetTrack?) async -> String? {
    guard let track,
      let frameRate = try? await track.load(.nominalFrameRate),
      frameRate.isFinite,
      frameRate > 0
    else {
      return nil
    }

    if frameRate.rounded() == frameRate {
      return "\(Int(frameRate)) fps"
    }

    return String(format: "%.2f fps", Double(frameRate))
  }

  private static func videoCodec(track: AVAssetTrack?) async -> String? {
    guard let track,
      let formatDescriptions = try? await track.load(.formatDescriptions),
      let formatDescription = formatDescriptions.first
    else {
      return nil
    }

    return codecName(for: CMFormatDescriptionGetMediaSubType(formatDescription))
  }

  private static func codecName(for mediaSubType: FourCharCode) -> String? {
    switch mediaSubType {
    case kCMVideoCodecType_H264:
      return "H.264"
    case kCMVideoCodecType_HEVC:
      return "HEVC"
    case kCMVideoCodecType_MPEG4Video:
      return "MPEG-4"
    case kCMVideoCodecType_JPEG:
      return "Motion JPEG"
    case kCMVideoCodecType_AppleProRes422:
      return "ProRes 422"
    case kCMVideoCodecType_AppleProRes4444:
      return "ProRes 4444"
    default:
      let code = fourCharacterCode(mediaSubType)
      return code.isEmpty ? nil : code
    }
  }

  private static func fourCharacterCode(_ code: FourCharCode) -> String {
    let bytes: [UInt8] = [
      UInt8((code >> 24) & 0xff),
      UInt8((code >> 16) & 0xff),
      UInt8((code >> 8) & 0xff),
      UInt8(code & 0xff),
    ]

    return String(bytes: bytes, encoding: .macOSRoman)?
      .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
  }
}

// MARK: - 外部资源辅助

struct ClipRecordDetailFileReference {
  let path: String
  let securityScopedBookmarkData: Data?

  init(path: String, securityScopedBookmarkData: Data?) {
    self.path = FileUtils.normalizedFileURL(fromPath: path).path
    self.securityScopedBookmarkData = securityScopedBookmarkData
  }

  init(file: FileRecord) {
    self.init(path: file.path, securityScopedBookmarkData: file.securityScopedBookmarkData)
  }

  var normalizedURL: URL {
    FileUtils.normalizedFileURL(fromPath: path)
  }
}

enum ClipRecordDetailURLResolver {
  static func webURL(from text: String?) -> URL? {
    guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines),
      !text.isEmpty
    else {
      return nil
    }

    if let url = URL(string: text), url.scheme != nil {
      return url
    }

    return URL(string: "https://\(text)")
  }
}

enum ClipRecordDetailImageSource {
  static func originalFileReference(for record: ClipRecord) -> ClipRecordDetailFileReference? {
    guard let imageFilePath = record.imageFilePath else {
      return nil
    }

    let url = FileUtils.normalizedFileURL(fromPath: imageFilePath)
    guard !isAppManagedImageURL(url) else {
      return nil
    }

    return ClipRecordDetailFileReference(
      path: url.path,
      securityScopedBookmarkData: record.imageSecurityScopedBookmarkData
    )
  }

  static func originalFileURL(for record: ClipRecord) -> URL? {
    originalFileReference(for: record)?.normalizedURL
  }

  private static func isAppManagedImageURL(_ url: URL) -> Bool {
    let storageURL = Constants.appSupportURL
      .appendingPathComponent("PasteboardImages")
      .standardizedFileURL
      .resolvingSymlinksInPath()
    let storagePath = storageURL.path

    return url.path == storagePath || url.path.hasPrefix("\(storagePath)/")
  }
}

enum ClipRecordDetailImageLoader {
  private static let logger = Logger(label: "kumu.clip-record-detail-image-loader")

  static func fullResolutionImage(for record: ClipRecord) -> NSImage? {
    guard let imageFilePath = record.imageFilePath, !imageFilePath.isEmpty else {
      logger.error("❌ 图片详情缺少原图路径: recordID=\(record.id.uuidString)")
      return nil
    }

    let access = ClipRecordFileAccess.scopedURL(
      path: imageFilePath,
      bookmarkData: record.imageSecurityScopedBookmarkData,
      purpose: "image-detail-original"
    )
    defer { access.stopAccessing() }

    let url = access.url
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
      !isDirectory.boolValue
    else {
      logger.error(
        "❌ 图片详情原图文件不存在或不是普通文件: recordID=\(record.id.uuidString), path=\(url.path), hasBookmark=\(record.imageSecurityScopedBookmarkData != nil), usedBookmark=\(access.usedBookmark), securityScoped=\(access.isAccessingSecurityScopedResource)"
      )
      return nil
    }

    guard let image = NSImage(contentsOfFile: url.path) else {
      logger.error(
        "❌ 图片详情原图解码失败: recordID=\(record.id.uuidString), path=\(url.path), hasBookmark=\(record.imageSecurityScopedBookmarkData != nil), usedBookmark=\(access.usedBookmark), securityScoped=\(access.isAccessingSecurityScopedResource)"
      )
      return nil
    }

    let sizeText =
      (try? FileUtils.fileSizeBytes(at: url)).map(DataSizeUtils.formatBytesToReadableSize)
      ?? "unknown"
    logger.debug(
      "🖼️ 图片详情原图读取成功: recordID=\(record.id.uuidString), path=\(url.path), fileSize=\(sizeText), imageSize=\(Int(image.size.width))x\(Int(image.size.height)), hasBookmark=\(record.imageSecurityScopedBookmarkData != nil), usedBookmark=\(access.usedBookmark), securityScoped=\(access.isAccessingSecurityScopedResource)"
    )
    return image
  }
}

enum ClipRecordDetailWorkspace {
  private static let logger = Logger(label: Constants.loggerLabel("clip-record-detail-workspace"))
  private static let finderBundleIdentifier = "com.apple.finder"

  static func open(_ url: URL) {
    guard NSWorkspace.shared.open(url) else {
      logger.warning("⚠️ 无法打开外部资源: path=\(url.path)")
      return
    }
  }

  static func open(_ fileReference: ClipRecordDetailFileReference) {
    let access = ClipRecordFileAccess.scopedURL(
      path: fileReference.path,
      bookmarkData: fileReference.securityScopedBookmarkData,
      purpose: "detail-open"
    )
    defer { access.stopAccessing() }

    open(access.url)
  }

  @discardableResult
  static func reveal(_ urls: [URL]) -> Bool {
    let existingURLs = urls.filter { url in
      FileManager.default.fileExists(atPath: url.path)
    }
    guard !existingURLs.isEmpty else {
      logger.warning("⚠️ Finder 显示失败，文件不存在或不可访问")
      return false
    }

    NSWorkspace.shared.activateFileViewerSelecting(existingURLs)
    requestFinderForeground()
    return true
  }

  private static func requestFinderForeground() {
    Task { @MainActor in
      await Task.yield()
      activateFinder()

      // Finder 可能会先处理文件选中，再创建或抬起窗口；延迟补一次激活可避免时序竞争。
      try? await Task.sleep(for: .milliseconds(250))
      activateFinder()
    }
  }

  @MainActor
  private static func activateFinder() {
    let activationOptions: NSApplication.ActivationOptions = [
      .activateAllWindows,
    ]

    _ = NSRunningApplication
      .runningApplications(withBundleIdentifier: finderBundleIdentifier)
      .first?
      .activate(options: activationOptions)

    guard let finderURL = NSWorkspace.shared.urlForApplication(
      withBundleIdentifier: finderBundleIdentifier
    ) else {
      logger.warning("⚠️ 无法定位 Finder.app")
      return
    }

    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = true
    NSWorkspace.shared.openApplication(
      at: finderURL,
      configuration: configuration
    ) { application, error in
      if let error {
        logger.warning("⚠️ Finder 激活失败: \(error.localizedDescription)")
        return
      }

      application?.activate(options: activationOptions)
    }
  }

  @discardableResult
  static func reveal(_ fileReferences: [ClipRecordDetailFileReference]) -> Bool {
    let accesses = fileReferences.map {
      ClipRecordFileAccess.scopedURL(
        path: $0.path,
        bookmarkData: $0.securityScopedBookmarkData,
        purpose: "detail-reveal"
      )
    }
    defer {
      for access in accesses {
        access.stopAccessing()
      }
    }

    return reveal(accesses.map(\.url))
  }

  static func defaultAppName(for url: URL, fallback: String = "Default App") -> String {
    guard let appURL = NSWorkspace.shared.urlForApplication(toOpen: url) else {
      return fallback
    }

    if let bundle = Bundle(url: appURL),
      let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String,
      !displayName.isEmpty
    {
      return displayName
    }

    let displayName = FileManager.default.displayName(atPath: appURL.path)
    return displayName.replacingOccurrences(of: ".app", with: "")
  }
}

private enum ClipRecordDetailDurationFormatter {
  static func string(from duration: TimeInterval?) -> String {
    guard let duration, duration.isFinite, duration > 0 else {
      return "--:--"
    }

    let totalSeconds = max(Int(duration.rounded()), 0)
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60

    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }

    return String(format: "%d:%02d", minutes, seconds)
  }
}
