import Foundation

extension Date {
  func relativeDescription(locale: Locale = .current) -> String {
    let now = Date()
    let calendar = Calendar.current
    let isZH = locale.identifier.starts(with: "zh-")

    let components = calendar.dateComponents(
      [.year, .month, .weekOfYear, .day, .hour, .minute], from: self, to: now)

    if let year = components.year, year > 0 {
      if isZH {
        return year == 1 ? "去年" : "\(year) 年前"
      } else {
        return year == 1 ? "last year" : "\(year) years ago"
      }
    }

    if let month = components.month, month > 0 {
      if isZH {
        return month == 1 ? "上个月" : "\(month) 个月前"
      } else {
        return month == 1 ? "last month" : "\(month) months ago"
      }
    }

    if let week = components.weekOfYear, week > 0 {
      if isZH {
        return week == 1 ? "上周" : "\(week) 周前"
      } else {
        return week == 1 ? "last week" : "\(week) weeks ago"
      }
    }

    if let day = components.day, day > 0 {
      if isZH {
        if day == 1 { return "昨天" }
        if day == 2 { return "前天" }
        return "\(day) 天前"
      } else {
        if day == 1 { return "yesterday" }
        return "\(day) days ago"
      }
    }

    if let hour = components.hour, hour > 0 {
      if isZH {
        return "\(hour) 小时前"
      } else {
        if hour == 1 { return "1 hour ago" }
        return "\(hour) hours ago"
      }
    }

    if let minute = components.minute, minute > 0 {
      if isZH {
        return "\(minute) 分钟前"
      } else {
        if minute == 1 { return "1 minute ago" }
        return "\(minute) minutes ago"
      }
    }

    if isZH {
      return "刚刚"
    } else {
      return "now"
    }
  }
}
