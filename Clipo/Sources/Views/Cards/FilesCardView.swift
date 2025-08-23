import SwiftUI

private let fileIconColor = Color(red: 0.75, green: 0.75, blue: 0.75)

struct FilesCardView: View {
  let clipRecord: ClipRecord
  private let title: String?
  private let filesCount: Int
  private let filesSize: Int64

  init(clipRecord: ClipRecord) {
    self.clipRecord = clipRecord

    filesCount = clipRecord.files?.count ?? 0
    filesSize = clipRecord.files?.reduce(0) { $0 + ($1.size) } ?? 0

    // Calculate title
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
      Text("No files")
    } else if filesCount == 1 {
      SingleFileCardView(file: clipRecord.files![0])
    } else {
      MultipleFilesCardView(files: clipRecord.files!)
    }

    CardBottomView(
      clipRecord: clipRecord,
      extraInfo: DataSizeUtils.formatBytesToReadableSize(filesSize),
      title: title
    )
  }
}

struct SingleFileCardView: View {
  let file: FileRecord
  let icon: NSImage
  let filename: String

  init(file: FileRecord) {
    self.file = file

    let url = FileUtils.normalizedFileURL(fromPath: file.path)
    let ext = FileUtils.fileExtension(of: url)

    self.icon = FileIconProvider.icon(for: ext)
    self.filename = FileUtils.filename(of: url)
  }

  var body: some View {
    // Split the path into two lines
    let splitIndex =
      file.path.index(file.path.endIndex, offsetBy: -36, limitedBy: file.path.startIndex)
      ?? file.path.startIndex
    let pathTextLine1 = String(file.path[..<splitIndex])
    let pathTextLine2 = String(file.path[splitIndex...])

    VStack(spacing: 0) {
      Image(nsImage: icon)
        .resizable()
        .frame(width: 64, height: 64)
        .padding(.top, 20)
        .foregroundColor(fileIconColor)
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
    }

  }
}

struct MultipleFilesCardView: View {
  let files: [FileRecord]

  init(files: [FileRecord]) {
    self.files = files.sorted { $0.createdAt < $1.createdAt }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(files) { file in
        let filename = String(file.path.split(separator: "/").last ?? "")
        let ext = String(filename.split(separator: ".").last ?? "")
        let icon = FileIconProvider.icon(for: ext)

        HStack(spacing: 5) {
          VStack {
            Image(nsImage: icon).resizable().frame(width: 18, height: 18)
              .foregroundColor(fileIconColor)
          }.frame(width: 24, height: 24)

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
        }
      }
    }
    .frame(maxHeight: UISizes.CardSize.height - UISizes.CardPadding, alignment: .top)
    .padding(.horizontal, 10)
    .padding(.top, 10)
  }
}
