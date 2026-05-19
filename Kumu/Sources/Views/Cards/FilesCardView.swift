import AppKit
import Defaults
import SwiftUI

private let fileIconColor = Color(red: 0.75, green: 0.75, blue: 0.75)

enum FilesCardLocalization {

  /// 使用数字占位符构造多文件标题，避免格式化参数类型不匹配导致崩溃。
  static func multipleFilesTitle(count: Int) -> String {
    String.localizedStringWithFormat(
      L10n.shared["card.title_files_with_count"],
      Int64(count)
    )
  }

  static func multipleFileItemInfo(for file: FileRecord) -> String {
    String(
      format: L10n.shared["%@ · %@"],
      fileKindLabel(for: file),
      DataSizeUtils.formatBytesToReadableSize(file.size)
    )
  }

  static func fileKindLabel(for file: FileRecord) -> String {
    if file.isDirectory {
      return L10n.shared["card.title_folder"]
    }

    let url = FileUtils.normalizedFileURL(fromPath: file.path)
    let fileExtension = FileUtils.fileExtension(of: url).uppercased()
    return fileExtension.isEmpty ? L10n.shared["card.title_file"] : fileExtension
  }
}

struct FilesCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord
  private let title: String?
  private let filesCount: Int

  init(clipRecord: ClipRecord) {
    self.clipRecord = clipRecord

    filesCount = clipRecord.files?.count ?? 0

    // 计算文件标题
    if filesCount == 1 {
      let url = FileUtils.normalizedFileURL(fromPath: clipRecord.files![0].path)
      let ext = FileUtils.fileExtension(of: url)
      title = ext.isEmpty ? nil : "\(ext.uppercased()) File"
    } else {
      title = "\(filesCount) Files"
    }
  }

  var body: some View {
    if filesCount == 0 {
      Text(L10n.shared["card.no_files"])
    } else if filesCount == 1 {
      SingleFileCardView(clipRecord: clipRecord)
    } else {
      MultipleFilesCardView(clipRecord: clipRecord)
    }
  }
}

struct SingleFileCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let file: FileRecord
  let icon: NSImage
  let filename: String
  let pathPrefix: String
  let fileExtension: String?
  let clipRecord: ClipRecord

  init(clipRecord: ClipRecord) {
    let file = clipRecord.files![0]
    self.file = file
    self.clipRecord = clipRecord

    let url = FileUtils.normalizedFileURL(fromPath: file.path)
    var ext = FileUtils.fileExtension(of: url)

    if file.isDirectory {
      ext = "directory"
    }

    self.icon = FileIconProvider.finderIcon(forPath: file.path, size: 72)
    self.filename = FileUtils.filename(of: url)
    self.pathPrefix = SingleFileCardView.pathPrefix(for: url)

    fileExtension = ext.isEmpty ? nil : ext.uppercased()
  }

  private static func pathPrefix(for url: URL) -> String {
    let directoryPath = url.deletingLastPathComponent().path
    return directoryPath == "/" ? "/" : "\(directoryPath)/"
  }

  var body: some View {
    VStack(spacing: 0) {

      FilePathTitleView(
        pathPrefix: pathPrefix,
        filename: filename,
        width: UISizes.CardContentWidth,
        lineLimit: 3
      )
      .padding(.top, 10)

      Image(nsImage: icon)
        .resizable()
        .scaledToFit()
        .frame(width: 72, height: 72)
        .padding(.top, 24)

      Spacer()
    }.frame(maxWidth: .infinity)

    VStack {
      Spacer()

      let fileTitle =
        fileExtension != nil
        ? String(format: L10n.shared["card.title_file_with_format"], fileExtension!)
        : L10n.shared["card.title_file"]

      CardBottomView(
        clipRecord: clipRecord,
        title: file.isDirectory
          ? L10n.shared["card.title_folder"]
          : fileTitle,
        extraInfo: DataSizeUtils.formatBytesToReadableSize(file.size),
      )
    }
  }
}

struct MultipleFilesCardView: View {
  @ObservedObject private var l10n = L10n.shared
  @Default(.improveListScrollingPerformance) private var improveListScrollingPerformance: Bool
  let clipRecord: ClipRecord
  let files: [FileRecord]

  init(clipRecord: ClipRecord) {
    self.clipRecord = clipRecord
    self.files = clipRecord.files!.sorted { $0.createdAt < $1.createdAt }
  }

  var body: some View {
    switch CardContentPresentation.presentation(
      improvesListScrollingPerformance: improveListScrollingPerformance
    ) {
    case .fixed:
      fixedCard
    case .scrollEdgeFade:
      scrollEdgeFadeCard
    }
  }

  private var fileList: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(files) { file in
        let filename = String(file.path.split(separator: "/").last ?? "")
        let icon = FileIconProvider.finderIcon(forPath: file.path, size: 24)

        HStack(alignment: .center, spacing: 5) {
          Image(nsImage: icon)
            .resizable()
            .scaledToFit()
            .frame(width: 24, height: 24)

          VStack(alignment: .leading, spacing: 0) {
            Text(filename)
              .font(.system(size: 12, weight: .medium))
              .lineLimit(1)
              .truncationMode(.tail)
              .foregroundColor(.primary)
            Text(FilesCardLocalization.multipleFileItemInfo(for: file))
              .font(.system(size: 9, weight: .medium))
              .foregroundColor(.secondary)
          }

          Spacer(minLength: 0)
        }
      }
    }
    .padding(.horizontal, 10)
    .padding(.top, 10)
  }

  private var fixedCard: some View {
    ZStack(alignment: .bottomLeading) {
      fileList
        .frame(
          width: UISizes.CardSize.width,
          height: CardPreviewLayout.contentHeight,
          alignment: .topLeading
        )
        .clipped()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

      bottomView
    }
    .allowsHitTesting(false)
  }

  private var scrollEdgeFadeCard: some View {
    ScrollView {
      fileList
      .frame(maxHeight: UISizes.CardSize.height - UISizes.CardPadding, alignment: .top)
    }
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
    }
    .allowsHitTesting(false)
    .scrollEdgeEffectHidden(false, for: .all)
    .safeAreaBar(
      edge: .bottom,
      content: {
        bottomView
      }
    )
  }

  private var bottomView: some View {
    let title = FilesCardLocalization.multipleFilesTitle(count: files.count)
    let extraInfo = DataSizeUtils.formatBytesToReadableSize(files.reduce(0) { $0 + $1.size })
    return CardBottomView(clipRecord: clipRecord, title: title, extraInfo: extraInfo)
  }
}
