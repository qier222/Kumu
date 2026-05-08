import Foundation

enum VideoDurationFormatter {
  static func string(from duration: TimeInterval?) -> String {
    guard let duration, duration.isFinite, duration > 0 else {
      return "--:--"
    }

    let totalSeconds = max(Int(duration.rounded()), 0)
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60

    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }

    return String(format: "%d:%02d", minutes, seconds)
  }
}
