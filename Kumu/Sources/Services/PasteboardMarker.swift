import AppKit

struct PasteboardMarker {
  static let markerType = NSPasteboard.PasteboardType("\(Constants.bundleIdentifier)/skip-log")
  static let payload: Data = Data(Constants.appName.lowercased().utf8)

  static func mark(_ pasteboard: NSPasteboard) {
    pasteboard.setData(payload, forType: markerType)
  }

  static func hasMarker(_ pasteboard: NSPasteboard) -> Bool {
    return pasteboard.data(forType: markerType) != nil
  }
}
