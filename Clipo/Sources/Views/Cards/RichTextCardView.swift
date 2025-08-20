import SwiftUI

struct RichTextCardView: View {
  let clipRecord: ClipRecord

  var body: some View {
    VStack {
      VStack {
        if clipRecord.richTextFormat == .rtf,
          let content = clipRecord.richTextContent,
          let rtfData = content.data(using: .utf8),
          let attributedString = try? NSAttributedString(
            data: rtfData,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
          )
        {
          RTFTextView(attributedString: attributedString)
            .frame(maxHeight: 100)
        } else if clipRecord.richTextFormat == .html {
          HTMLWebView(html: clipRecord.richTextContent ?? "")
            .frame(maxWidth: .infinity, maxHeight: 100)
            .background(.clear)
        }
        Spacer()
      }.padding(8)

      CardBottomView(clipRecord: clipRecord)

    }
    .frame(width: UISizes.CardSize.width, height: UISizes.CardSize.height)
    .background(.white.opacity(0.8))
    .cornerRadius(16)
    // .glassEffect(.clear, in: .rect(cornerRadius: 16.0))
  }
}
