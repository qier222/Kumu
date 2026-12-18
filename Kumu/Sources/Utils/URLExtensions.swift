import Foundation

extension URL {
  var displayHostPort: String {
    guard let host = self.host else { return "" }
    let cleanHost = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    if let port = self.port {
      return "\(cleanHost):\(port)"
    }
    return cleanHost
  }

  var displayHostPortWithPath: String {
    var result = (host ?? "").replacingOccurrences(
      of: "^www\\.", with: "", options: .regularExpression)
    if let port = port {
      result += ":\(port)"
    }
    if path != "/" {
      result += path
    }
    return result
  }
}
