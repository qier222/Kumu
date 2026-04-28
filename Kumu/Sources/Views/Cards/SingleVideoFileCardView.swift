import AppKit
import SwiftUI

struct SingleVideoFileCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord
  let file: FileRecord
  let icon: String
  let filename: String
  let fileExtension: String?
  @State private var videoThumbnail: Data?
  @State private var videoDuration: TimeInterval?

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
    self.icon = FileIconProvider.icon(for: ext)
    self.filename = FileUtils.filename(of: url)
    self.fileExtension = ext.isEmpty ? nil : ext.uppercased()
    _videoThumbnail = State(initialValue: file.videoThumbnail)
    _videoDuration = State(initialValue: file.videoDuration)
  }

  var body: some View {
    VStack(spacing: 0) {
      Text(filename)
        .font(.system(size: 13, weight: .medium))
        .lineLimit(2)
        .truncationMode(.tail)
        .foregroundColor(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)

      if let thumbnail = videoThumbnail ?? file.videoThumbnail,
        let nsImage = NSImage(data: thumbnail)
      {
        VideoCoverView(image: nsImage, duration: videoDuration ?? file.videoDuration)
          .padding(.top, 8)
      } else {
        Image(systemName: icon)
          .font(.system(size: 56))
          .padding(.top, 20)
          .foregroundColor(.secondary)
      }
    }
    .padding(.horizontal, 10)
    .padding(.top, 8)
    .frame(maxWidth: .infinity)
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
      if let duration = message.duration {
        videoDuration = duration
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
}

private struct VideoCoverView: View {
  private let coverHeight: CGFloat = 128

  let image: NSImage
  let duration: TimeInterval?

  var body: some View {
    ZStack {
      Color.black

      Image(nsImage: image)
        .resizable()
        .scaledToFit()
        .frame(width: UISizes.CardContentWidth, height: coverHeight)

      VideoDurationBadge(duration: duration)
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }
    .frame(width: UISizes.CardContentWidth, height: coverHeight)
    .clipShape(.rect(cornerRadius: 6))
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

private enum VideoDurationFormatter {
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
