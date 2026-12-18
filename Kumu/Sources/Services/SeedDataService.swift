import AppKit
import Defaults
import Foundation
import Logging
import SwiftData

struct SeedDataService {
  private let logger = Logger(label: Constants.loggerLabel("seed-data-service"))
  private let modelContainer: ModelContainer
  private let finalizeExampleRecords: Bool

  init(modelContainer: ModelContainer, finalizeExampleRecords: Bool = true) {
    self.modelContainer = modelContainer
    self.finalizeExampleRecords = finalizeExampleRecords
  }

  @discardableResult
  func seedIfNeeded() async -> Bool {
    await seed(force: false)
  }

  @discardableResult
  func seed(force: Bool) async -> Bool {
    if !force && Defaults[.hasSeededSampleData] {
      logger.info("🧪 Seed skipped: already seeded")
      return false
    }

    do {
      let examplesSpaceID = try createSeedShell()
      let didCreateExampleRecords = await seedExampleRecords(in: examplesSpaceID)

      Defaults[.hasSeededSampleData] = true
      logger.info("✅ Seed data created successfully")
      return didCreateExampleRecords
    } catch {
      logger.error("❌ Failed to seed data: \(error)")
      return false
    }
  }

  private func createSeedShell() throws -> UUID {
    let modelContext = ModelContext(modelContainer)
    let examplesSpace = ClipSpace(name: "Examples", icon: "⛳", iconType: .emoji)

    try modelContext.transaction {
      modelContext.insert(examplesSpace)

      let source = ClipRecordSource.kumu
      let now = Date()
      let historyTexts = Self.localizedHistoryTexts

      for (index, text) in historyTexts.enumerated() {
        let date = now.addingTimeInterval(-TimeInterval(index))
        let record = ClipRecord(
          id: UUID(), type: .text,
          createdAt: date,
          lastPasteAt: date,
          sourceApp: source.name,
          sourceAppBundleId: source.bundleId,
          text: text,
          textCount: text.count
        )
        modelContext.insert(record)
      }
    }

    return examplesSpace.id
  }

  private func seedExampleRecords(in spaceID: UUID) async -> Bool {
    let clipRecordStorageService = ClipRecordStorageService(modelContainer: modelContainer)
    let clipSpaceStorageService = ClipSpaceStorageService(modelContainer: modelContainer)
    var didCreateAllRecords = true

    let randomizedExampleRecords = Self.localizedExampleRecords.shuffled()

    for exampleRecord in randomizedExampleRecords.reversed() {
      guard
        let recordID = await clipRecordStorageService.addText(
          source: exampleRecord.source,
          text: exampleRecord.text,
          hiddenInHistory: true
        )
      else {
        didCreateAllRecords = false
        continue
      }

      if finalizeExampleRecords {
        _ = await clipRecordStorageService.finalizeTextRecordFromCopy(
          recordID: recordID,
          text: exampleRecord.text,
          richText: exampleRecord.richText,
          richTextFormat: exampleRecord.richTextFormat
        )
      }
      await clipSpaceStorageService.moveRecordToSpace(recordID: recordID, spaceID: spaceID)
    }

    return didCreateAllRecords
  }

  private static var localizedHistoryTexts: [String] {
    historyTextsByLanguage[L10n.shared.effectiveLanguage] ?? historyTextsByLanguage["en"] ?? []
  }

  private static var localizedExampleRecords: [ExampleSeedRecord] {
    [
      ExampleSeedRecord(source: .kumu, text: "#0000FF"),
      ExampleSeedRecord(source: .kumu, text: "#FE4B07"),
      ExampleSeedRecord(source: .safari, text: "https://www.apple.com/macbook-air/"),
      ExampleSeedRecord(source: .textEdit, text: longText),
      ExampleSeedRecord(
        source: .terminal,
        text: terminalPlainText,
        richText: terminalRTF,
        richTextFormat: .rtf
      ),
    ]
  }

  private static let historyTextsByLanguage: [String: [String]] = [
    "de": [
      """
      Greife jederzeit auf alles zu, was du kopiert hast.

      Drücke ⇧⌘V, um Kumu zu öffnen, wähle einen Eintrag aus und drücke Return oder doppelklicke, um ihn in eine beliebige App einzufügen.
      """,
      """
      Über das Kontextmenü oder per Drag & Drop fügst du Einträge einem Space hinzu.

      Beim Löschen des Verlaufs bleiben Einträge in Spaces erhalten.
      """,
    ],
    "en": [
      """
      Keep anything you've copied within reach.

      Press ⇧⌘V to open Kumu, choose an item, then press Return or double-click to paste it into any app.
      """,
      """
      Use the right-click menu or drag an item to add it to a Space.

      When you clear History, items in Spaces are not affected.
      """,
    ],
    "ja": [
      """
      コピーした内容は、いつでも取り出せます。

      ⇧⌘V で Kumu を開き、項目を選んで Return キーまたはダブルクリックで任意のアプリに貼り付けられます。
      """,
      """
      右クリックメニューまたはドラッグで、項目を Space に追加できます。

      履歴を消去しても、Space 内の項目は影響を受けません。
      """,
    ],
    "ko": [
      """
      복사한 모든 내용을 언제든 다시 꺼내 쓸 수 있어요.

      ⇧⌘V를 눌러 Kumu를 열고, 항목을 선택한 뒤 Return 키를 누르거나 더블 클릭하면 어느 앱에든 붙여넣을 수 있어요.
      """,
      """
      오른쪽 클릭 메뉴나 드래그로 항목을 Space에 추가하세요.

      기록을 지워도 Space에 있는 항목은 영향을 받지 않아요.
      """,
    ],
    "zh": [
      """
      随时取用你复制过的任何内容。

      按下 ⇧⌘V 唤出 Kumu，选择记录，回车或鼠标双击粘贴到任意应用。
      """,
      """
      右键菜单或拖拽，将记录加入空间。

      清除历史时，空间中的记录不受影响。
      """,
    ],
  ]

  private static let longText = """
When I was 17, I read a quote that went something like, “If you live each day as if it was your last someday you'll most certainly be right.” It made an impression on me. 

And since then, for the past 33 years, I've looked in the mirror every morning and asked myself, “If today were the last day of my life, would I want to do what I am about to do today?” And whenever the answer has been no for too many days in a row, I know I need to change something. 

“If today were the last day of my life, would I want to do what I am about to do today?”

Remembering that I'll be dead soon is the most important tool I've ever encountered to help me make the big choices in life. Because almost everything — all external expectations, all pride, all fear of embarrassment or failure — these things just fall away in the face of death, leaving only what is truly important. 

Remembering that you are going to die is the best way I know to avoid the trap of thinking you have something to lose.You are already naked, there is no reason not to follow your heart. 

About a year ago, I was diagnosed with cancer. I had a scan at 7:30 in the morning, and it clearly showed a tumor on my pancreas. I didn't even know what a pancreas was. The doctors told me [that] this was almost certainly a type of cancer that is incurable. And that I should expect to live no longer than three to six months.

My doctor advised me to go home and get my affairs in order, which is doctors code for “prepare to die”. 

It means to try and tell your kids everything you thought you'd have the next 10 years to tell them in just a few months. It means to make sure everything is buttoned up. So that will be as easy as possible for your family. It means to say your goodbyes. I lived with that diagnosis all day. 

Later that evening, I had a biopsy, where they stuck an endoscope down my throat through my stomach and into my intestines, put a needle into my pancreas and got a few cells from the tumor. I was sedated. But my wife who was there told me that when they viewed the cells under a microscope, the doctor started crying. 

Because it turned out to be a very rare form of pancreatic cancer, that is curable with surgery. I had the surgery, and thankfully, I'm fine now. This was the closest I've been to facing death. And I hope it's the closest I get for a few more decades, having lived through it. 

I can now say this to you with a bit more certainty than when death was a useful but purely intellectual concept. No one wants to die. Even people who want to go to heaven, don't want to die to get there. 

And yet, death is the destination we all share. No one has ever escaped it. And that is as it should be. Because death is very likely the single best invention of life. It’s life's change agent, it clears out the old to make way for the new. 

Right now the new is you. But someday not too long from now, you will gradually become the old and be cleared away. Sorry to be so dramatic. But it's quite true. 

Your time is limited. So don't waste it living someone else's life. Don't be trapped by dogma, which is living with the results of other people's thinking. Don't let the noise of others opinions drown out your own inner voice. 

And most important, have the courage to follow your heart and intuition. 

They somehow already know what you truly want to become. Everything else is secondary. When I was young, there was an amazing publication called “The Whole Earth Catalog”, which was one of the bibles of my generation. It was created by a fellow named Stuart Brand not far from here in Menlo Park. And he brought it to life with his poetic touch. 

This was in the late 60s before personal computers and desktop publishing. So it was all made with typewriters, scissors and Polaroid cameras. It was sort of like Google and paperback form 35 years before Google came along. It was idealistic, overflowing with neat tools and great notions. 

Stewart and his team put out several issues of the whole earth catalog. And then when it had run its course, they put out a final issue. 

It was the mid 1970s and I was your age. 

On the back cover of their final issue was a photograph of an early morning country road. The kind you might find yourself hitchhiking on if you were so adventurous. Beneath it, were the words, 

“Stay hungry, stay foolish”

It was their farewell message as they signed off. 

Stay hungry. Stay foolish. 

And I've always wished that for myself. And now as you graduate to begin anew, I wish that for you. 

Stay hungry. Stay foolish. 

Thank you all very much.
"""

  private static var terminalPlainText: String {
    guard
      let data = terminalRTF.data(using: .utf8),
      let attributedString = try? NSAttributedString(
        data: data,
        options: [.documentType: NSAttributedString.DocumentType.rtf],
        documentAttributes: nil
      )
    else {
      return "Terminal RTF"
    }

    return attributedString.string.trimmingCharacters(in: .newlines)
  }

  private static let terminalRTF = #"""
    {\rtf1\ansi\ansicpg936\cocoartf2870
    \cocoatextscaling0\cocoaplatform0{\fonttbl\f0\fnil\fcharset0 Menlo-Bold;\f1\fnil\fcharset0 Menlo-Regular;\f2\fnil\fcharset0 Menlo-Italic;
    }
    {\colortbl;\red255\green255\blue255;\red0\green0\blue0;\red202\green51\blue35;\red57\green192\blue38;
    \red170\green171\blue37;\red86\green32\blue244;\red219\green39\blue218;\red56\green185\blue199;\red199\green199\blue199;
    \red116\green116\blue116;\red255\green255\blue255;}
    {\*\expandedcolortbl;;\csgray\c0;\cssrgb\c83899\c28663\c18026;\cssrgb\c25706\c77963\c19557;
    \cssrgb\c72331\c71682\c18599;\cssrgb\c41681\c25958\c96648;\cssrgb\c89513\c29736\c88485;\cssrgb\c25546\c77007\c82023;\cssrgb\c82112\c82112\c82112;
    \csgenericrgb\c45371\c45371\c45371;\csgray\c100000;}
    \pard\tx560\tx1120\tx1680\tx2240\tx2800\tx3360\tx3920\tx4480\tx5040\tx5600\tx6160\tx6720\pardirnatural\partightenfactor0

    \f0\b\fs22 \cf2 \CocoaLigature0 Colors:
    \f1\b0 \
    \cf3 \uc0\u9632  RED\cf2   \cf4 \uc0\u9632  GREEN\cf2   \cf5 \uc0\u9632  YELLOW\cf2   \cf6 \uc0\u9632  BLUE\cf2 \
    \cf7 \uc0\u9632  MAGENTA\cf2   \cf8 \uc0\u9632  CYAN\cf2   \cf9 \uc0\u9632  WHITE\cf2 \
    \

    \f0\b Text Styles:
    \f1\b0 \

    \f0\b Bold
    \f1\b0 \
    \cf10 Dim\cf2 \

    \f2\i Italic
    \f1\i0 \
    \ul Underline\ulnone \
    \cf11 \cb2 Reverse\cf2 \cb1 \
    \

    \f0\b Unicode:
    \f1\b0 \
    Symbols: \uc0\u9733  \u9734  \u10003  \u10007  \u8594  \u8592  \u8593  \u8595 \
    Blocks : \uc0\u9617 \u9618 \u9619 \u9608 \
    Box    : \uc0\u9556 \u9552 \u9559  \u9553  \u9562 \u9565 \
    Emoji  : \uc0\u55357 \u56960  \u9889  \u55357 \u56741 \u65039  \u55357 \u56550 \
    \

    \f0\b Gradient:
    \f1\b0 \
    \cf3 \uc0\u9632 \cf5 \uc0\u9632 \cf4 \uc0\u9632 \cf8 \uc0\u9632 \cf6 \uc0\u9632 \cf7 \uc0\u9632 \cf2 \
    \

    \f0\b Cursor Control:
    \f1\b0  Loading...\
    \

    \f0\b Terminal Info:
    \f1\b0 \
    \cf4 Width :\cf2  80 columns\
    \cf4 Height:\cf2  24 rows\
    \

    \f0\b Progress Bar:
    \f1\b0 \
    \cf8 [\uc0\u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9608 \u9617 \u9617 ] 100%\cf2 \
    \
    \cf4 Terminal capabilities look good.}
    """#

  private struct ExampleSeedRecord {
    let source: ClipRecordSource
    let text: String
    let richText: String?
    let richTextFormat: RichTextFormat?

    init(
      source: ClipRecordSource,
      text: String,
      richText: String? = nil,
      richTextFormat: RichTextFormat? = nil
    ) {
      self.source = source
      self.text = text
      self.richText = richText
      self.richTextFormat = richTextFormat
    }
  }
}
