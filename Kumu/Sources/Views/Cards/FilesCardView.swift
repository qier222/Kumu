import AppKit
import SwiftUI

private let fileIconColor = Color(red: 0.75, green: 0.75, blue: 0.75)

private enum FilesCardLocalization {

  /// 使用数字占位符构造多文件标题，避免格式化参数类型不匹配导致崩溃。
  static func multipleFilesTitle(count: Int) -> String {
    String.localizedStringWithFormat(
      L10n.shared["card.title_files_with_count"],
      Int64(count)
    )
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

    self.icon = FileIconProvider.finderIcon(forPath: file.path, size: 64)
    self.filename = FileUtils.filename(of: url)

    fileExtension = ext.isEmpty ? nil : ext.uppercased()
  }

  var body: some View {
    // 将路径拆成两行，保留尾部便于识别文件位置
    let splitIndex =
      file.path.index(file.path.endIndex, offsetBy: -36, limitedBy: file.path.startIndex)
      ?? file.path.startIndex
    let pathTextLine1 = String(file.path[..<splitIndex])
    let pathTextLine2 = String(file.path[splitIndex...])

    VStack(spacing: 0) {
      Image(nsImage: icon)
        .resizable()
        .scaledToFit()
        .frame(width: 64, height: 64)
        .padding(.top, 20)
      Text(filename)
        .font(.system(size: 13, weight: .medium))
        .lineLimit(1)
        .truncationMode(.middle)
        .foregroundColor(.primary)
        .padding(.top, 18)
        .padding(.horizontal, 8)
      VStack {
        Text(pathTextLine1)
          .lineLimit(1)
          .truncationMode(.head)
        Text(pathTextLine2)
          .lineLimit(1)
      }
      .font(.system(size: 10, weight: .medium))
      .foregroundColor(.secondary)
      .padding(.top, 4)
      .padding(.horizontal, 16)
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
  let clipRecord: ClipRecord
  let files: [FileRecord]

  init(clipRecord: ClipRecord) {
    self.clipRecord = clipRecord
    self.files = clipRecord.files!.sorted { $0.createdAt < $1.createdAt }
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 8) {
        ForEach(files) { file in
          let filename = String(file.path.split(separator: "/").last ?? "")
          let ext = String(filename.split(separator: ".").last ?? "")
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
              Text("\(ext.uppercased()) · \(DataSizeUtils.formatBytesToReadableSize(file.size))")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.secondary)
            }

            Spacer(minLength: 0)
          }
        }
      }
      .frame(maxHeight: UISizes.CardSize.height - UISizes.CardPadding, alignment: .top)
      .padding(.horizontal, 10)
      .padding(.top, 10)
    }
    .introspect(.scrollView, on: .macOS(.v26)) { scrollView in
      scrollView.verticalScroller = nil
    }
    .allowsHitTesting(false)
    .scrollEdgeEffectStyle(.soft, for: .bottom)
    .safeAreaBar(
      edge: .bottom,
      content: {
        let title = FilesCardLocalization.multipleFilesTitle(count: files.count)
        let extraInfo = DataSizeUtils.formatBytesToReadableSize(files.reduce(0) { $0 + $1.size })
        CardBottomView(clipRecord: clipRecord, title: title, extraInfo: extraInfo)
      }
    )
  }
}
