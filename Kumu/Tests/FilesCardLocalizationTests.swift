import XCTest

@testable import Kumu

final class FilesCardLocalizationTests: XCTestCase {

  func testMultipleFileItemInfoUsesLocalizedFolderTitleForDirectories() {
    withRestoredLanguage {
      let folder = FileRecord(
        path: "/tmp/KumuFolder",
        size: 1_024,
        isDirectory: true
      )
      let expectations = [
        ("en", "Folder"),
        ("zh", "文件夹"),
        ("de", "Ordner"),
        ("ja", "フォルダ"),
        ("ko", "폴더"),
      ]

      for (language, folderTitle) in expectations {
        L10n.shared.language = language

        XCTAssertTrue(
          FilesCardLocalization.multipleFileItemInfo(for: folder).hasPrefix("\(folderTitle) · "),
          "Expected folder item info to start with \(folderTitle) for \(language)"
        )
      }
    }
  }

  func testMultipleFileItemInfoUsesLocalizedFileTitleWhenExtensionIsMissing() {
    withRestoredLanguage {
      L10n.shared.language = "zh"
      let file = FileRecord(path: "/tmp/LICENSE", size: 512)

      XCTAssertTrue(
        FilesCardLocalization.multipleFileItemInfo(for: file).hasPrefix("文件 · ")
      )
    }
  }

  private func withRestoredLanguage(_ run: () -> Void) {
    let previousLanguage = L10n.shared.language
    defer { L10n.shared.language = previousLanguage }

    run()
  }
}
