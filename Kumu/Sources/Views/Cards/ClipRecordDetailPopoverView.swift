import SwiftUI

// MARK: - 入口

struct ClipRecordDetailPopoverView: View {
  let clipRecord: ClipRecord

  var body: some View {
    switch clipRecord.type {
    case .text:
      ClipRecordTextDetailPopoverView(clipRecord: clipRecord)
    case .richText:
      ClipRecordRichTextDetailPopoverView(clipRecord: clipRecord)
    case .link:
      ClipRecordLinkDetailPopoverView(clipRecord: clipRecord)
    case .image:
      ClipRecordImageDetailPopoverView(clipRecord: clipRecord)
    case .files:
      ClipRecordFilesDetailPopoverView(clipRecord: clipRecord)
    case .video:
      ClipRecordVideoDetailPopoverView(clipRecord: clipRecord)
    case .color:
      ClipRecordColorDetailPopoverView(clipRecord: clipRecord)
    }
  }
}

// MARK: - 类型详情弹出层

private struct ClipRecordTextDetailPopoverView: View {
  let clipRecord: ClipRecord

  var body: some View {
    ClipRecordDetailPopoverLayout(
      clipRecord: clipRecord,
      footerItems: ClipRecordDetailFooterFormatter.textInfo(for: clipRecord.text ?? "")
    ) {
      ClipRecordDetailTextContent(
        text: clipRecord.text ?? "",
        sourceAppBundleId: clipRecord.sourceAppBundleId
      )
    }
  }
}

private struct ClipRecordRichTextDetailPopoverView: View {
  let clipRecord: ClipRecord

  var body: some View {
    ClipRecordDetailPopoverLayout(
      clipRecord: clipRecord,
      footerItems: ClipRecordDetailFooterFormatter.textInfo(
        for: clipRecord.text ?? clipRecord.richText ?? ""
      )
    ) {
      ClipRecordDetailRichTextContent(clipRecord: clipRecord)
    }
  }
}

private struct ClipRecordLinkDetailPopoverView: View {
  let clipRecord: ClipRecord

  private var url: URL? {
    ClipRecordDetailURLResolver.webURL(from: clipRecord.text)
  }

  var body: some View {
    ClipRecordDetailPopoverLayout(
      clipRecord: clipRecord,
      footerItems: ClipRecordDetailFooterFormatter.linkInfo(for: clipRecord.text),
      action: ClipRecordDetailAction.make(for: clipRecord)
    ) {
      ClipRecordDetailLinkContent(url: url)
    }
  }
}

private struct ClipRecordImageDetailPopoverView: View {
  let clipRecord: ClipRecord

  var body: some View {
    ClipRecordDetailPopoverLayout(
      clipRecord: clipRecord,
      footerRows: ClipRecordDetailFooterFormatter.imageInfo(for: clipRecord),
      action: ClipRecordDetailAction.make(for: clipRecord)
    ) {
      ClipRecordDetailImageContent(clipRecord: clipRecord)
    }
  }
}

private struct ClipRecordFilesDetailPopoverView: View {
  let clipRecord: ClipRecord

  private var sortedFiles: [FileRecord] {
    (clipRecord.files ?? []).sorted { $0.createdAt < $1.createdAt }
  }

  var body: some View {
    ClipRecordDetailPopoverLayout(
      clipRecord: clipRecord,
      footerItems: ClipRecordDetailFooterFormatter.filesInfo(for: sortedFiles),
      action: ClipRecordDetailAction.make(for: clipRecord)
    ) {
      if sortedFiles.count == 1, let file = sortedFiles.first {
        ClipRecordDetailSingleFileContent(file: file)
      } else {
        ClipRecordDetailMultipleFilesContent(files: sortedFiles)
      }
    }
  }
}

private struct ClipRecordVideoDetailPopoverView: View {
  let clipRecord: ClipRecord

  @State private var videoMetadata: VideoFileMetadata?

  private var sortedFiles: [FileRecord] {
    (clipRecord.files ?? []).sorted { $0.createdAt < $1.createdAt }
  }

  private var fileVideoMetadata: VideoFileMetadata? {
    guard let file = sortedFiles.first else { return nil }
    return VideoFileMetadataCache.metadata(for: file)
  }

  private var displayedVideoMetadata: VideoFileMetadata? {
    videoMetadata ?? fileVideoMetadata
  }

  var body: some View {
    ClipRecordDetailPopoverLayout(
      clipRecord: clipRecord,
      footerRows: ClipRecordDetailFooterFormatter.videoInfo(
        for: clipRecord,
        metadata: displayedVideoMetadata
      ),
      action: ClipRecordDetailAction.make(for: clipRecord)
    ) {
      if let file = sortedFiles.first {
        ClipRecordDetailVideoContent(file: file, metadata: displayedVideoMetadata)
      } else {
        ClipRecordDetailPlaceholder(systemImage: "film", title: L10n.shared["card.no_files"])
      }
    }
    .onAppear(perform: retainFileVideoMetadata)
    .onChange(of: sortedFiles.first?.id) {
      retainFileVideoMetadata()
    }
    .onChange(of: sortedFiles.first?.videoMetadata) {
      retainFileVideoMetadata()
    }
    .onReceive(
      NotificationCenter.default.publisher(for: Notifications.VideoThumbnailUpdated.name)
    ) { notification in
      guard
        let message = Notifications.VideoThumbnailUpdated.makeMessage(notification),
        message.recordID == clipRecord.id,
        message.fileID == sortedFiles.first?.id,
        let metadata = VideoFileMetadata(encoded: message.videoMetadata)
      else {
        return
      }

      videoMetadata = metadata
    }
  }

  private func retainFileVideoMetadata() {
    videoMetadata = fileVideoMetadata
  }
}

private struct ClipRecordColorDetailPopoverView: View {
  let clipRecord: ClipRecord

  var body: some View {
    ClipRecordDetailPopoverLayout(
      clipRecord: clipRecord,
      footerItems: ClipRecordDetailFooterFormatter.colorInfo(for: clipRecord)
    ) {
      ClipRecordDetailColorContent(clipRecord: clipRecord)
    }
  }
}
