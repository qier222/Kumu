import AppKit
import SwiftUI

private enum ClipRecordDetailMetrics {
  static let width: CGFloat = 760
  static let height: CGFloat = 560
  static let contentCornerRadius: CGFloat = 12
  static let chromePadding: CGFloat = 14
}

// MARK: - 基础布局

struct ClipRecordDetailPopoverLayout<Content: View>: View {
  @Environment(AppState.self) private var appState

  private let clipRecord: ClipRecord
  private let footerRows: [[String]]
  private let action: ClipRecordDetailAction?
  private let content: Content

  init(
    clipRecord: ClipRecord,
    footerItems: [String],
    action: ClipRecordDetailAction? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.clipRecord = clipRecord
    self.footerRows = [footerItems]
    self.action = action
    self.content = content()
  }

  init(
    clipRecord: ClipRecord,
    footerRows: [[String]],
    action: ClipRecordDetailAction? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.clipRecord = clipRecord
    self.footerRows = footerRows
    self.action = action
    self.content = content()
  }

  var body: some View {
    VStack(spacing: 0) {
      ClipRecordDetailHeader(clipRecord: clipRecord)

      content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .clipShape(.rect(cornerRadius: ClipRecordDetailMetrics.contentCornerRadius))
        .overlay {
          RoundedRectangle(cornerRadius: ClipRecordDetailMetrics.contentCornerRadius)
            .stroke(Color.primary.opacity(0.1), lineWidth: 0.5)
        }
        .padding(.horizontal, ClipRecordDetailMetrics.chromePadding)
        .padding(.top, 2)

      ClipRecordDetailFooter(rows: footerRows, action: action)
    }
    .frame(width: ClipRecordDetailMetrics.width, height: ClipRecordDetailMetrics.height)
    .background(.regularMaterial)
    .background {
      ClipRecordDetailKeyMonitor(
        isEnabled: appState.detailPopoverClipRecordID == clipRecord.id,
        onSpace: {
          appState.hideDetailPopover()
        }
      )
    }
  }
}

private struct ClipRecordDetailHeader: View {
  let clipRecord: ClipRecord

  var body: some View {
    HStack(alignment: .center, spacing: 10) {
      ClipRecordDetailTypeBadge(clipRecord: clipRecord)

      Spacer(minLength: 12)

      ClipRecordDetailSpaceMenu(clipRecord: clipRecord)
    }
    .padding(.horizontal, ClipRecordDetailMetrics.chromePadding)
    .padding(.top, 12)
    .padding(.bottom, 8)
  }
}

private struct ClipRecordDetailFooter: View {
  let rows: [[String]]
  let action: ClipRecordDetailAction?

  var body: some View {
    HStack(alignment: .bottom, spacing: 12) {
      ClipRecordDetailFooterInfoView(rows: rows)
        .frame(maxWidth: .infinity, alignment: .leading)

      if let action {
        ClipRecordDetailActionButton(action: action)
      }
    }
    .padding(.horizontal, ClipRecordDetailMetrics.chromePadding)
    .padding(.vertical, 12)
  }
}

private struct ClipRecordDetailKeyMonitor: NSViewRepresentable {
  let isEnabled: Bool
  let onSpace: () -> Void

  func makeCoordinator() -> Coordinator {
    Coordinator(isEnabled: isEnabled, onSpace: onSpace)
  }

  func makeNSView(context: Context) -> NSView {
    let view = KeyMonitorView()
    context.coordinator.view = view
    context.coordinator.installMonitorIfNeeded()
    return view
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    context.coordinator.view = nsView
    context.coordinator.isEnabled = isEnabled
    context.coordinator.onSpace = onSpace
    context.coordinator.installMonitorIfNeeded()
  }

  static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
    coordinator.removeMonitor()
    coordinator.view = nil
  }

  final class Coordinator {
    weak var view: NSView?
    var isEnabled: Bool
    var onSpace: () -> Void
    private var monitor: Any?

    init(isEnabled: Bool, onSpace: @escaping () -> Void) {
      self.isEnabled = isEnabled
      self.onSpace = onSpace
    }

    func installMonitorIfNeeded() {
      guard monitor == nil else {
        return
      }

      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
        self?.handle(event) ?? event
      }
    }

    func removeMonitor() {
      guard let monitor else {
        return
      }

      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
      guard isEnabled, view?.window != nil, isSpace(event) else {
        return event
      }

      onSpace()
      return nil
    }

    private func isSpace(_ event: NSEvent) -> Bool {
      let relevantModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]
      guard event.modifierFlags.intersection(relevantModifiers).isEmpty,
        let scalar = event.charactersIgnoringModifiers?.unicodeScalars.first
      else {
        return false
      }

      return scalar.value == 0x20
    }
  }

  final class KeyMonitorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
      nil
    }
  }
}

private struct ClipRecordDetailTypeBadge: View {
  let clipRecord: ClipRecord

  var body: some View {
    Text(ClipRecordDetailPresentation.title(for: clipRecord))
      .font(.system(size: 13, weight: .semibold))
      .foregroundStyle(.primary)
      .lineLimit(1)
  }
}

private struct ClipRecordDetailActionButton: View {
  let action: ClipRecordDetailAction
  @State private var isHovered = false

  var body: some View {
    Button {
      action.perform()
    } label: {
      Text(action.title)
        .font(.system(size: 10, weight: .semibold))
        .lineLimit(1)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(.primary)
        .background(isHovered ? Color.secondary.opacity(0.12) : Color.clear)
        .clipShape(Capsule())
        .overlay {
          Capsule()
            .stroke(Color.secondary.opacity(isHovered ? 0.35 : 0.22), lineWidth: 1)
        }
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
  }
}

private struct ClipRecordDetailFooterInfoView: View {
  let rows: [[String]]

  var body: some View {
    Text(attributedText)
      .font(.system(size: 11, weight: .medium))
      .textSelection(.enabled)
      .lineLimit(nil)
      .fixedSize(horizontal: false, vertical: true)
      .multilineTextAlignment(.leading)
  }

  private var attributedText: AttributedString {
    var result = AttributedString()

    for row in rows.map({ $0.filter { !$0.isEmpty } }).filter({ !$0.isEmpty }).enumerated() {
      if row.offset > 0 {
        result.append(AttributedString("\n"))
      }

      append(row: row.element, to: &result)
    }

    return result
  }

  private func append(row: [String], to result: inout AttributedString) {
    for item in row.enumerated() {
      if item.offset > 0 {
        var separator = AttributedString("  •  ")
        separator.foregroundColor = Color.secondary.opacity(0.55)
        result.append(separator)
      }

      var itemText = AttributedString(item.element)
      itemText.foregroundColor = Color.secondary
      result.append(itemText)
    }
  }
}
