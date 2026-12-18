import AppKit
import SwiftUI

struct SingleVideoFileCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord
  let file: FileRecord
  let icon: NSImage
  let filename: String
  let pathPrefix: String
  let fileExtension: String?
  @State private var videoThumbnail: Data?
  @State private var videoMetadata: VideoFileMetadata?

  private var title: String {
    let videoTitle = L10n.shared["card.title_video"]
    guard let fileExtension else {
      return videoTitle
    }
    return "\(fileExtension) \(videoTitle)"
  }

  init(clipRecord: ClipRecord) {
    let file = clipRecord.files![0]
    let url = FileUtils.normalizedFileURL(fromPath: file.path)
    let ext = FileUtils.fileExtension(of: url)

    self.clipRecord = clipRecord
    self.file = file
    self.icon = FileIconProvider.finderIcon(forPath: file.path, size: 72)
    self.filename = FileUtils.filename(of: url)
    self.pathPrefix = SingleVideoFileCardView.pathPrefix(for: url)
    self.fileExtension = ext.isEmpty ? nil : ext.uppercased()
    _videoThumbnail = State(initialValue: VideoThumbnailCache.thumbnail(for: file))
    _videoMetadata = State(initialValue: VideoFileMetadataCache.metadata(for: file))
  }

  private static func pathPrefix(for url: URL) -> String {
    let directoryPath = url.deletingLastPathComponent().path
    return directoryPath == "/" ? "/" : "\(directoryPath)/"
  }

  private var displayedThumbnail: Data? {
    videoThumbnail ?? VideoThumbnailCache.thumbnail(for: file)
  }

  private var fileVideoMetadata: VideoFileMetadata? {
    VideoFileMetadataCache.metadata(for: file)
  }

  private var displayedDuration: TimeInterval? {
    (videoMetadata ?? fileVideoMetadata)?.duration
  }

  var body: some View {
    VStack(spacing: 0) {
      FilePathTitleView(
        pathPrefix: pathPrefix,
        filename: filename,
        width: UISizes.CardContentWidth
      )

      if let nsImage = displayedThumbnailImage {
        VideoCoverView(image: nsImage, duration: displayedDuration)
          .padding(.top, 6)
      } else {
        Image(nsImage: icon)
          .resizable()
          .scaledToFit()
          .frame(width: 72, height: 72)
          .padding(.top, 24)
      }
    }
    .padding(.horizontal, 10)
    .padding(.top, 8)
    .frame(maxWidth: .infinity)
    .onAppear(perform: retainFileVideoMetadata)
    .onChange(of: file.videoThumbnail) {
      retainFileVideoMetadata()
    }
    .onChange(of: file.videoMetadata) {
      retainFileVideoMetadata()
    }
    .onReceive(
      NotificationCenter.default.publisher(for: Notifications.VideoThumbnailUpdated.name)
    ) {
      notification in
      guard
        let message = Notifications.VideoThumbnailUpdated.makeMessage(notification),
        message.recordID == clipRecord.id,
        message.fileID == file.id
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

    VStack {
      Spacer()

      CardBottomView(
        clipRecord: clipRecord,
        title: title,
        extraInfo: DataSizeUtils.formatBytesToReadableSize(file.size),
      )
    }
  }

  private func retainFileVideoMetadata() {
    if let thumbnail = VideoThumbnailCache.thumbnail(for: file) {
      videoThumbnail = thumbnail
    }
    videoMetadata = fileVideoMetadata
  }

  private var displayedThumbnailImage: NSImage? {
    guard let thumbnail = displayedThumbnail else {
      return nil
    }

    return ImageRenderCache.shared.image(
      forKey: "video-thumbnail:\(file.id.uuidString):\(thumbnail.count)",
      data: thumbnail
    )
  }
}

private struct VideoCoverView: View {
  private let coverHeight: CGFloat = 128
  private let cornerRadius: CGFloat = 10

  let image: NSImage
  let duration: TimeInterval?

  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    ZStack {
      Image(nsImage: image)
        .resizable()
        .interpolation(.high)
        .scaledToFill()
        .frame(width: UISizes.CardContentWidth, height: coverHeight)
        .clipped()

      VideoDurationBadge(duration: duration)
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }
    .frame(width: UISizes.CardContentWidth, height: coverHeight)
    .clipShape(.rect(cornerRadius: cornerRadius))
    .overlay(
      RoundedRectangle(cornerRadius: cornerRadius)
        .stroke(colorScheme == .light ? .white.opacity(0.8) : .white.opacity(0.1), lineWidth: 1)
    )
  }
}

private struct VideoDurationBadge: View {
  let duration: TimeInterval?

  var body: some View {
    HStack(spacing: 2) {
      Image(systemName: "video")
        .font(.system(size: 9, weight: .bold))
      Text(VideoDurationFormatter.string(from: duration))
        .font(.system(size: 9, weight: .semibold))
        .monospacedDigit()
    }
    .foregroundStyle(.white)
    .padding(.vertical, 4)
    .padding(.horizontal, 6)
    .background {
      RoundedRectangle(cornerRadius: 99, style: .continuous)
        .fill(.black.opacity(0.4))
    }
  }
}
