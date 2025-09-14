import Foundation

extension Date {
  func relativeDescription(locale: Locale = .current) -> String {
    let now = Date()
    let calendar = Calendar.current

    let components = calendar.dateComponents(
      [.year, .month, .weekOfYear, .day, .hour, .minute], from: self, to: now)

    if let year = components.year, year > 0 {
      return year == 1
        ? String(localized: "date.last_year")
        : String(format: String(localized: "date.x_years_ago"), year)
    }

    if let month = components.month, month > 0 {
      return month == 1
        ? String(localized: "date.last_month")
        : String(format: String(localized: "date.x_months_ago"), month)
    }

    if let week = components.weekOfYear, week > 0 {
      return week == 1
        ? String(localized: "date.last_week")
        : String(format: String(localized: "date.x_weeks_ago"), week)
    }

    if let day = components.day, day > 0 {
      if day == 1 { return String(localized: "date.yesterday") }
      if day == 2 { return String(localized: "date.day_before_yesterday") }
      return String(format: String(localized: "date.x_days_ago"), day)
    }

    if let hour = components.hour, hour > 0 {
      if hour == 1 { return String(localized: "date.1_hour_ago") }
      return String(format: String(localized: "date.x_hours_ago"), hour)
    }

    if let minute = components.minute, minute > 0 {

      if minute == 1 { return String(localized: "date.1_minute_ago") }
      return String(format: String(localized: "date.x_minutes_ago"), minute)
    }

    return String(localized: "date.now")
  }
}
