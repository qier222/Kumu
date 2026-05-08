import SwiftUI

struct RichTextCardView: View {
  @ObservedObject private var l10n = L10n.shared
  let clipRecord: ClipRecord

  var body: some View {
    // VStack {
    //   if clipRecord.richTextFormat == .rtf,
    //     let content = clipRecord.richText,
    //     let rtfData = content.data(using: .utf8),
    //     let attributedString = try? NSAttributedString(
    //       data: rtfData,
    //       options: [.documentType: NSAttributedString.DocumentType.rtf],
    //       documentAttributes: nil
    //     )
    //   {
    //     RTFTextView(attributedString: attributedString)
    //       .frame(maxWidth: .infinity, maxHeight: .infinity)
    //   } else if clipRecord.richTextFormat == .html {
    //     HTMLWebView(html: clipRecord.richText ?? "")
    //       .frame(maxWidth: .infinity, maxHeight: .infinity)
    //       .background(.clear)
    //   }
    // }.padding(0)

    VStack(alignment: .leading) {
      Text(clipRecord.text ?? "")
        .font(.body)
        .foregroundColor(.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .monospaced(MonospacedApps.isMonospaced(bundleId: clipRecord.sourceAppBundleId ?? ""))
    }
    .padding([.top, .horizontal], 10)
    .frame(alignment: .topLeading)

    VStack {
      Spacer()

      let extraInfo = String(
        format: L10n.shared["card.title_text_with_count"], clipRecord.textCount ?? 0)
      CardBottomView(
        clipRecord: clipRecord, title: L10n.shared["card.title_rich_text"], extraInfo: extraInfo)
    }
  }
}
