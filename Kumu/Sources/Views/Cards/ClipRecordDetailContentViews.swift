import AppKit
import SwiftUI

// MARK: - 内容视图

struct ClipRecordDetailTextContent: View {
  @ObservedObject private var l10n = L10n.shared

  let text: String
  let sourceAppBundleId: String?

  private var displayText: String {
    text.replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n")
  }

  var body: some View {
    ClipRecordDetailPlainTextView(
      text: displayText.isEmpty ? l10n["card.detail.no_content"] : displayText,
      isPlaceholder: displayText.isEmpty,
      isMonospaced: MonospacedApps.isMonospaced(bundleId: sourceAppBundleId ?? "")
    )
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct ClipRecordDetailRichTextContent: View {
  let clipRecord: ClipRecord

  var body: some View {
    switch clipRecord.richTextFormat {
    case .html:
      ClipRecordDetailHTMLWebView(html: clipRecord.richText ?? clipRecord.text ?? "")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.clear)
    case .rtf:
      if let attributedString {
        RTFTextView(attributedString: attributedString)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ClipRecordDetailTextContent(
          text: clipRecord.text ?? clipRecord.richText ?? "",
          sourceAppBundleId: clipRecord.sourceAppBundleId
        )
      }
    case nil:
      ClipRecordDetailTextContent(
        text: clipRecord.text ?? clipRecord.richText ?? "",
        sourceAppBundleId: clipRecord.sourceAppBundleId
      )
    }
  }

  private var attributedString: NSAttributedString? {
    guard let content = clipRecord.richText,
      let rtfData = content.data(using: .utf8)
    else {
      return nil
    }

    guard
      let attributedString = try? NSAttributedString(
        data: rtfData,
        options: [.documentType: NSAttributedString.DocumentType.rtf],
        documentAttributes: nil
      )
    else {
      return nil
    }

    return Self.systemFontAttributedString(from: attributedString)
  }

  private static func systemFontAttributedString(from attributedString: NSAttributedString)
    -> NSAttributedString
  {
    let mutableString = NSMutableAttributedString(attributedString: attributedString)
    let fullRange = NSRange(location: 0, length: mutableString.length)

    mutableString.enumerateAttribute(.font, in: fullRange) { value, range, _ in
      let sourceFont = value as? NSFont
      let pointSize = max(sourceFont?.pointSize ?? 14, 11)
      let traits = sourceFont.map { NSFontManager.shared.traits(of: $0) } ?? []
      let weight: NSFont.Weight = traits.contains(.boldFontMask) ? .semibold : .regular
      var font = NSFont.systemFont(ofSize: pointSize, weight: weight)

      if traits.contains(.italicFontMask) {
        font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
      }

      mutableString.addAttribute(.font, value: font, range: range)
    }

    return mutableString
  }
}

struct ClipRecordDetailLinkContent: View {
  @ObservedObject private var l10n = L10n.shared

  let url: URL?

  var body: some View {
    if let url {
      ClipRecordDetailURLWebView(url: url)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else {
      ClipRecordDetailPlaceholder(systemImage: "link", title: l10n["card.detail.no_content"])
    }
  }
}

struct ClipRecordDetailSingleFileContent: View {
  let file: FileRecord

  private var fileInfo: ClipRecordDetailFileInfo {
    ClipRecordDetailFileInfo(file: file)
  }

  var body: some View {
    VStack(spacing: 14) {
      Image(nsImage: FileIconProvider.finderIcon(forPath: file.path, size: 160))
        .resizable()
        .interpolation(.high)
        .scaledToFit()
        .frame(width: 160, height: 160)

      VStack(spacing: 4) {
        Text(fileInfo.filename)
          .font(.system(size: 18, weight: .semibold))
          .lineLimit(2)
          .multilineTextAlignment(.center)
          .truncationMode(.middle)

        Text(fileInfo.kind)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      .frame(maxWidth: 420)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .padding(24)
  }
}

struct ClipRecordDetailMultipleFilesContent: View {
  @ObservedObject private var l10n = L10n.shared

  let files: [FileRecord]

  var body: some View {
    if files.isEmpty {
      ClipRecordDetailPlaceholder(systemImage: "doc.on.doc", title: l10n["card.no_files"])
    } else {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 6) {
          ForEach(files.indices, id: \.self) { index in
            ClipRecordDetailFileRow(file: files[index], index: index)
          }
        }
        .padding(12)
      }
      .scrollEdgeEffectStyle(.soft, for: .vertical)
    }
  }
}

private struct ClipRecordDetailFileRow: View {
  let file: FileRecord
  let index: Int

  private var fileInfo: ClipRecordDetailFileInfo {
    ClipRecordDetailFileInfo(file: file)
  }

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(nsImage: FileIconProvider.finderIcon(forPath: file.path, size: 36))
        .resizable()
        .interpolation(.high)
        .scaledToFit()
        .frame(width: 36, height: 36)

      VStack(alignment: .leading, spacing: 4) {
        Text(fileInfo.filename)
          .font(.system(size: 12, weight: .semibold))
          .lineLimit(1)
          .truncationMode(.middle)

        Text(fileInfo.path)
          .font(.system(size: 10))
          .foregroundStyle(.secondary)
          .lineLimit(2)
          .truncationMode(.middle)
          .textSelection(.enabled)

        HStack(spacing: 8) {
          Text(fileInfo.kind)
          Text(fileInfo.sizeText)
          if let modifiedText = fileInfo.modifiedText {
            Text(modifiedText)
          }
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(.tertiary)
        .lineLimit(1)
      }

      Spacer(minLength: 0)
    }
    .padding(.vertical, 8)
    .padding(.horizontal, 10)
    .background(Color.primary.opacity(index.isMultiple(of: 2) ? 0.035 : 0.015))
    .clipShape(.rect(cornerRadius: 8))
  }
}

struct ClipRecordDetailImageContent: View {
  @ObservedObject private var l10n = L10n.shared

  let clipRecord: ClipRecord

  var body: some View {
    ZStack {
      ClipRecordDetailCheckerboardView()

      if let image = detailImage {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ClipRecordDetailPlaceholder(
          systemImage: "exclamationmark.triangle",
          title: l10n["card.detail.image_file_read_failed"]
        )
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var detailImage: NSImage? {
    ClipRecordDetailImageLoader.fullResolutionImage(for: clipRecord)
  }
}

struct ClipRecordDetailVideoContent: View {
  let file: FileRecord
  let metadata: ClipRecordDetailVideoMetadata?

  @State private var thumbnailData: Data?
  @State private var fileAccess: ClipRecordFileAccess.ScopedURL

  init(file: FileRecord, metadata: ClipRecordDetailVideoMetadata?) {
    self.file = file
    self.metadata = metadata
    _thumbnailData = State(initialValue: file.videoThumbnail)
    _fileAccess = State(
      initialValue: ClipRecordFileAccess.scopedURL(for: file, purpose: "video-detail-playback")
    )
  }

  private var fileURL: URL {
    fileAccess.url
  }

  var body: some View {
    Group {
      if metadata?.isPlayable == true {
        ClipRecordDetailAVPlayerView(url: fileURL)
          .background(.black)
      } else {
        Button {
          ClipRecordDetailWorkspace.open(fileURL)
        } label: {
          ClipRecordDetailVideoPoster(
            file: file,
            thumbnailData: thumbnailData,
            openTitle: "Open in \(ClipRecordDetailWorkspace.defaultAppName(for: fileURL))"
          )
        }
        .buttonStyle(.plain)
      }
    }
    .onChange(of: file.id) {
      fileAccess.stopAccessing()
      fileAccess = ClipRecordFileAccess.scopedURL(for: file, purpose: "video-detail-playback")
      thumbnailData = file.videoThumbnail
    }
    .onReceive(
      NotificationCenter.default.publisher(for: Notifications.VideoThumbnailUpdated.name)
    ) { notification in
      guard
        let message = Notifications.VideoThumbnailUpdated.makeMessage(notification),
        message.fileID == file.id
      else {
        return
      }

      if let thumbnail = message.thumbnail {
        thumbnailData = thumbnail
      }
    }
  }
}

private struct ClipRecordDetailVideoPoster: View {
  let file: FileRecord
  let thumbnailData: Data?
  let openTitle: String

  var body: some View {
    ZStack {
      Color.black

      if let thumbnailData,
        let thumbnail = NSImage(data: thumbnailData)
      {
        Image(nsImage: thumbnail)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        Image(nsImage: FileIconProvider.finderIcon(forPath: file.path, size: 120))
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .frame(width: 120, height: 120)
      }

      VStack(spacing: 8) {
        Image(systemName: "play.circle.fill")
          .font(.system(size: 46, weight: .semibold))
        Text(openTitle)
          .font(.system(size: 13, weight: .semibold))
      }
      .foregroundStyle(.white)
      .padding(.horizontal, 14)
      .padding(.vertical, 12)
      .background(.black.opacity(0.42))
      .clipShape(.rect(cornerRadius: 12))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

struct ClipRecordDetailColorContent: View {
  @ObservedObject private var l10n = L10n.shared

  let clipRecord: ClipRecord

  private var rawColor: String {
    clipRecord.color ?? clipRecord.text ?? ""
  }

  var body: some View {
    VStack(spacing: 16) {
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .fill(ColorUtils.stringToColor(rawColor) ?? Color.secondary.opacity(0.25))
        .frame(width: 220, height: 220)
        .overlay {
          RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(.white.opacity(0.35), lineWidth: 1)
        }

      Text(rawColor.isEmpty ? l10n["card.detail.no_content"] : rawColor)
        .font(.system(size: 15, weight: .medium, design: .monospaced))
        .foregroundStyle(rawColor.isEmpty ? .secondary : .primary)
        .textSelection(.enabled)
        .lineLimit(4)
        .multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .padding(24)
  }
}

struct ClipRecordDetailPlaceholder: View {
  let systemImage: String
  let title: String

  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: systemImage)
        .font(.system(size: 30, weight: .medium))

      Text(title)
        .font(.caption)
    }
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

private struct ClipRecordDetailCheckerboardView: View {
  @Environment(\.colorScheme) private var colorScheme

  private let squareSize: CGFloat = 8

  var body: some View {
    Canvas { context, size in
      let columns = Int(ceil(size.width / squareSize))
      let rows = Int(ceil(size.height / squareSize))

      for row in 0..<rows {
        for column in 0..<columns where (row + column).isMultiple(of: 2) {
          let rect = CGRect(
            x: CGFloat(column) * squareSize,
            y: CGFloat(row) * squareSize,
            width: squareSize,
            height: squareSize
          )
          context.fill(Path(rect), with: .color(checkerColor))
        }
      }
    }
  }

  private var checkerColor: Color {
    colorScheme == .light ? .black.opacity(0.04) : .white.opacity(0.06)
  }
}

private struct ClipRecordDetailFileInfo {
  let filename: String
  let path: String
  let kind: String
  let sizeText: String
  let modifiedText: String?

  init(file: FileRecord) {
    let url = FileUtils.normalizedFileURL(fromPath: file.path)
    let values = try? url.resourceValues(forKeys: [
      .localizedTypeDescriptionKey,
      .contentModificationDateKey,
    ])

    filename = FileUtils.filename(of: url)
    path = url.path
    kind = values?.localizedTypeDescription ?? Self.fallbackKind(for: file, url: url)
    sizeText =
      file.isDirectory
      ? L10n.shared["card.title_folder"]
      : DataSizeUtils.formatBytesToReadableSize(file.size)

    if let date = values?.contentModificationDate {
      modifiedText = date.formatted(date: .abbreviated, time: .shortened)
    } else {
      modifiedText = nil
    }
  }

  private static func fallbackKind(for file: FileRecord, url: URL) -> String {
    if file.isDirectory {
      return L10n.shared["card.title_folder"]
    }

    let fileExtension = FileUtils.fileExtension(of: url).uppercased()
    return fileExtension.isEmpty
      ? L10n.shared["card.title_file"] : "\(fileExtension) \(L10n.shared["card.title_file"])"
  }
}
