import AppKit
import SwiftUI

struct RTFTextView: NSViewRepresentable {
  let attributedString: NSAttributedString
  let backgroundColor: NSColor?
  let colorScheme: ColorScheme?

  init(
    attributedString: NSAttributedString,
    backgroundColor: NSColor? = nil,
    colorScheme: ColorScheme? = nil
  ) {
    self.attributedString = attributedString
    self.backgroundColor = backgroundColor
    self.colorScheme = colorScheme
  }

  func makeNSView(context: Context) -> NSScrollView {
    let scrollView = NSScrollView()
    scrollView.drawsBackground = backgroundColor != nil
    scrollView.backgroundColor = backgroundColor ?? .clear
    scrollView.borderType = .noBorder
    scrollView.hasVerticalScroller = true
    scrollView.autohidesScrollers = true

    let textView = NSTextView()
    textView.isEditable = false
    textView.isSelectable = true
    textView.drawsBackground = backgroundColor != nil
    textView.backgroundColor = backgroundColor ?? .clear
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.autoresizingMask = [.width]
    textView.textContainerInset = NSSize(width: 14, height: 14)
    textView.textContainer?.lineFragmentPadding = 0
    textView.textContainer?.widthTracksTextView = true
    textView.textContainer?.heightTracksTextView = false
    textView.textContainer?.containerSize = NSSize(
      width: scrollView.contentSize.width,
      height: CGFloat.greatestFiniteMagnitude
    )

    scrollView.documentView = textView
    return scrollView
  }

  func updateNSView(_ scrollView: NSScrollView, context: Context) {
    guard let textView = scrollView.documentView as? NSTextView else {
      return
    }

    textView.textStorage?.setAttributedString(attributedString)
    scrollView.drawsBackground = backgroundColor != nil
    scrollView.backgroundColor = backgroundColor ?? .clear
    textView.drawsBackground = backgroundColor != nil
    textView.backgroundColor = backgroundColor ?? .clear
    textView.appearance = colorScheme.flatMap { scheme in
      NSAppearance(named: scheme == .light ? .aqua : .darkAqua)
    }
    textView.textContainer?.containerSize = NSSize(
      width: scrollView.contentSize.width,
      height: CGFloat.greatestFiniteMagnitude
    )
  }
}
