import Foundation

extension URL {
  var displayHost: String {
    guard let host = self.host else { return "" }
    let cleanHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    if let port = self.port {
      return "\(cleanHost):\(port)"
    }
    return cleanHost
  }
}
