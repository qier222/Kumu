import AppKit
import Foundation
import Logging
import SwiftUI
import UniformTypeIdentifiers

enum ClipRecordInternalDrag {
  static let recordType = UTType(exportedAs: "\(Constants.bundleIdentifier).clip-record-id")
  static let recordPasteboardType = NSPasteboard.PasteboardType(recordType.identifier)
  static let acceptedDropPasteboardTypes: [NSPasteboard.PasteboardType] = [
    recordPasteboardType,
    .string,
    .URL,
    .rtf,
    .html,
    .tiff,
    .png,
    .fileURL,
  ]
  private static let logger = Logger(label: Constants.loggerLabel("clip-record-internal-drag"))

  static func registerRecordID(_ recordID: UUID, on provider: NSItemProvider) {
    logger.info("🧷 注册卡片内部拖拽载荷: \(recordID.uuidString)")
    provider.registerDataRepresentation(forTypeIdentifier: recordType.identifier, visibility: .all)
    { completion in
      completion(Data(recordID.uuidString.utf8), nil)
      return nil
    }
  }

  static func makePasteboardItem(for record: ClipRecord) -> NSPasteboardItem {
    let item = NSPasteboardItem()
    item.setString(record.id.uuidString, forType: recordPasteboardType)

    switch record.type {
    case .text, .color:
      setString(record.text, on: item)
    case .link:
      setString(record.text, on: item)
      if let text = record.text, let url = URL(string: text) {
        item.setString(url.absoluteString, forType: .URL)
      }
    case .richText:
      setString(record.text, on: item)
      if let richText = record.richText {
        switch record.richTextFormat ?? .rtf {
        case .rtf:
          item.setString(richText, forType: .rtf)
        case .html:
          item.setString(richText, forType: .html)
        }
      }
    case .image:
      if let imageFilePath = record.imageFilePath {
        let url = ClipRecordFileAccess.resolvedURL(path: imageFilePath)
        item.setString(url.absoluteString, forType: .fileURL)
      } else if let imageThumbnail = record.imageThumbnail,
        let image = NSImage(data: imageThumbnail),
        let data = image.tiffRepresentation
      {
        item.setData(data, forType: .tiff)
      }
    case .files, .video:
      let urls = (record.files ?? []).map { URL(fileURLWithPath: $0.path) }
      if let firstURL = urls.first {
        item.setString(firstURL.absoluteString, forType: .fileURL)
      }
      setString(urls.map(\.path).joined(separator: "\n"), on: item)
    }

    return item
  }

  static func decodeRecordID(from data: Data) -> UUID? {
    guard let uuidString = String(data: data, encoding: .utf8) else {
      return nil
    }
    return UUID(uuidString: uuidString)
  }

  static func recordID(from pasteboard: NSPasteboard) -> UUID? {
    if let uuidString = pasteboard.string(forType: recordPasteboardType),
      let recordID = UUID(uuidString: uuidString)
    {
      return recordID
    }
    if let data = pasteboard.data(forType: recordPasteboardType),
      let recordID = decodeRecordID(from: data)
    {
      return recordID
    }
    return nil
  }

  static func resolveRecordID(
    from pasteboard: NSPasteboard,
    appState: AppState,
    maxAge: TimeInterval = AppState.clipRecordDragFallbackMaxAge
  ) -> UUID? {
    recordID(from: pasteboard) ?? appState.currentDraggingClipRecordID(maxAge: maxAge)
  }

  static func canAcceptDrop(
    from pasteboard: NSPasteboard,
    appState: AppState,
    maxAge: TimeInterval = AppState.clipRecordDragFallbackMaxAge
  ) -> Bool {
    resolveRecordID(from: pasteboard, appState: appState, maxAge: maxAge) != nil
  }

  static func canLoadRecordID(from providers: [NSItemProvider]) -> Bool {
    let canLoad = providers.contains { $0.hasItemConformingToTypeIdentifier(recordType.identifier) }
    logger.info(
      "🪝 检查拖拽载荷: providers=\(providers.count), canLoadRecordID=\(canLoad)"
    )
    return canLoad
  }

  static func loadRecordID(from providers: [NSItemProvider]) async -> UUID? {
    guard
      let provider = providers.first(where: {
        $0.hasItemConformingToTypeIdentifier(recordType.identifier)
      })
    else {
      logger.error("❌ providers 中没有找到 recordID 载荷")
      return nil
    }

    return await loadRecordID(from: provider)
  }

  static func loadRecordID(from provider: NSItemProvider) async -> UUID? {
    await withCheckedContinuation { continuation in
      provider.loadDataRepresentation(forTypeIdentifier: recordType.identifier) { data, _ in
        let recordID = data.flatMap(decodeRecordID(from:))
        if let recordID {
          logger.info("✅ 成功解析拖拽卡片 ID: \(recordID.uuidString)")
        } else {
          logger.error("❌ 解析拖拽卡片 ID 失败")
        }
        continuation.resume(returning: recordID)
      }
    }
  }

  private static func setString(_ text: String?, on item: NSPasteboardItem) {
    guard let text, !text.isEmpty else {
      return
    }
    item.setString(text, forType: .string)
  }
}

final class ClipRecordDropTargetNSView: NSView {
  var isDropEnabled: Bool = true {
    didSet {
      guard isDropEnabled != oldValue else { return }
      syncRegisteredDraggedTypes()
      if !isDropEnabled {
        setDropTargeted(false)
      }
    }
  }
  var canAcceptPasteboard: ((NSPasteboard) -> Bool)?
  var onDropTargetedChanged: ((Bool) -> Void)?
  var onPerformDrop: ((NSPasteboard) -> Bool)?

  private var isCurrentlyTargeted = false

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    syncRegisteredDraggedTypes()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // Pass normal mouse events (left-click, hover, drag-reorder) through to SwiftUI.
  // AppKit's drag destination lookup uses bounds + registeredDraggedTypes independently of hitTest.
  override func hitTest(_ point: NSPoint) -> NSView? {
    nil
  }

  override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
    guard isDropEnabled, canAcceptPasteboard?(sender.draggingPasteboard) == true else {
      setDropTargeted(false)
      return []
    }
    setDropTargeted(true)
    return .copy
  }

  override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
    guard isDropEnabled, canAcceptPasteboard?(sender.draggingPasteboard) == true else {
      setDropTargeted(false)
      return []
    }
    setDropTargeted(true)
    return .copy
  }

  override func draggingExited(_ sender: (any NSDraggingInfo)?) {
    setDropTargeted(false)
  }

  override func draggingEnded(_ sender: any NSDraggingInfo) {
    setDropTargeted(false)
  }

  override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
    guard isDropEnabled, canAcceptPasteboard?(sender.draggingPasteboard) == true else {
      setDropTargeted(false)
      return false
    }
    return true
  }

  override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
    setDropTargeted(false)
    guard isDropEnabled else { return false }
    return onPerformDrop?(sender.draggingPasteboard) ?? false
  }

  private func syncRegisteredDraggedTypes() {
    if isDropEnabled {
      registerForDraggedTypes(ClipRecordInternalDrag.acceptedDropPasteboardTypes)
    } else {
      unregisterDraggedTypes()
    }
  }

  private func setDropTargeted(_ targeted: Bool) {
    guard isCurrentlyTargeted != targeted else { return }
    isCurrentlyTargeted = targeted
    onDropTargetedChanged?(targeted)
  }
}

struct ClipRecordDropTargetView: NSViewRepresentable {
  let isEnabled: Bool
  let canAcceptPasteboard: (NSPasteboard) -> Bool
  let onDropTargetedChanged: (Bool) -> Void
  let onPerformDrop: (NSPasteboard) -> Bool

  func makeNSView(context: Context) -> ClipRecordDropTargetNSView {
    let view = ClipRecordDropTargetNSView()
    configure(view)
    return view
  }

  func updateNSView(_ nsView: ClipRecordDropTargetNSView, context: Context) {
    configure(nsView)
  }

  private func configure(_ view: ClipRecordDropTargetNSView) {
    view.isDropEnabled = isEnabled
    view.canAcceptPasteboard = canAcceptPasteboard
    view.onDropTargetedChanged = onDropTargetedChanged
    view.onPerformDrop = onPerformDrop
  }
}
