import AppKit

struct PasteboardMarker {
  static let markerType = NSPasteboard.PasteboardType("\(Constants.bundleIdentifier)/skip-log")
  static let payload: Data = Data(Constants.appName.lowercased().utf8)

  static func mark(_ pasteboard: NSPasteboard) {
    pasteboard.addTypes([markerType], owner: nil)
    pasteboard.setData(payload, forType: markerType)
  }

  static func hasMarker(_ pasteboard: NSPasteboard) -> Bool {
    guard pasteboard.types?.contains(markerType) == true else {
      return false
    }
    return pasteboard.data(forType: markerType) != nil
  }
}
