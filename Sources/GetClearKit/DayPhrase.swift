// DayPhrase.swift
//
// Reads one day phrase into a DayReference and resolves it against today. The single date
// grammar behind parseDate (due dates) and parseRange (what to show).
//
// Supported forms (an optional leading "on" is ignored):
//   Relative days:  "today", "tomorrow", "yesterday"
//   Weekday names:  "monday" … "sunday", also "next friday", "this friday"
//   Month + day:    "march 15", "mar 15"
//   Month+day+year: "march 10 2027", "march 10, 2027", "10 march 2027", "mar 20, 26"
//   ISO date:       "2026-03-15"
//   US date:        "3/10/2027", "3/10/27"
//   Short date:     "3/15", "3-15"
//
// A weekday or a date with no year means the next one after today, never today itself:
// whoever means today says "today".

import Foundation

/// A day as written: pinned to a date, a month and day still needing a year, or a weekday
/// still needing a week.
enum DayReference: Equatable {
    case fixed(Date)
    case yearless(month: Int, day: Int)
    case weekday(Int)

    /// The next one after today. "march 15" said on March 15 is next year and "tuesday" said
    /// on a Tuesday is next week, at any hour.
    func nextOccurrence(after now: Date, cal: Calendar) -> Date? {
        switch self {
        case let .fixed(date):
            return date
        case let .yearless(month, day):
            let year = cal.component(.year, from: now)
            guard let date = Self.date(year, month, day, cal) else { return nil }
            return date > cal.startOfDay(for: now) ? date : Self.date(year + 1, month, day, cal)
        case let .weekday(num):
            return cal.nextDate(after: now, matching: DateComponents(weekday: num), matchingPolicy: .nextTime)
        }
    }

    /// The latest one on or before `end`. This is how the start of a range reads, so
    /// "december 20 to january 5" crosses the new year and "monday to friday" said on a
    /// Wednesday starts two days ago.
    func latestOccurrence(onOrBefore end: Date, cal: Calendar) -> Date? {
        switch self {
        case let .fixed(date):
            return date
        case let .yearless(month, day):
            let year = cal.component(.year, from: end)
            guard let date = Self.date(year, month, day, cal) else { return nil }
            return date > end ? Self.date(year - 1, month, day, cal) : date
        case let .weekday(num):
            let daysBack = (cal.component(.weekday, from: end) - num + 7) % 7
            return cal.date(byAdding: .day, value: -daysBack, to: cal.startOfDay(for: end))
        }
    }

    private static func date(_ year: Int, _ month: Int, _ day: Int, _ cal: Calendar) -> Date? {
        cal.date(from: DateComponents(year: year, month: month, day: day))
    }
}

/// Reads a day phrase, or nil when it isn't one. `now` anchors "today", "tomorrow" and
/// "yesterday"; everything else is resolved later by the caller.
func parseDayPhrase(_ s: String, cal: Calendar, now: Date) -> DayReference? {
    let lower = s.lowercased().trimmingCharacters(in: .whitespaces)
        .replacingOccurrences(of: #"^on\s+"#, with: "", options: .regularExpression)

    switch lower {
    case "today": return .fixed(now)
    case "tomorrow": return cal.date(byAdding: .day, value: 1, to: now).map(DayReference.fixed)
    case "yesterday": return cal.date(byAdding: .day, value: -1, to: now).map(DayReference.fixed)
    default: break
    }

    let bare = lower.replacingOccurrences(of: #"^(?:next|this)\s+"#, with: "", options: .regularExpression)
    if let num = weekdayNumbers[bare] { return .weekday(num) }

    let parts = lower.split(separator: " ").map(String.init)
    switch parts.count {
    case 1:
        return parseNumericDay(parts[0], cal: cal)
    case 2:
        guard let month = monthNumbers[parts[0]], let day = Int(parts[1]) else { return nil }
        return .yearless(month: month, day: day)
    case 3:
        return monthDayYear(parts).flatMap { cal.date(from: $0) }.map(DayReference.fixed)
    default:
        return nil
    }
}

// MARK: - Forms

private let weekdayNumbers = ["sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4,
                              "thursday": 5, "friday": 6, "saturday": 7]

private let monthNumbers = ["january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6,
                            "july": 7, "august": 8, "september": 9, "october": 10, "november": 11, "december": 12,
                            "jan": 1, "feb": 2, "mar": 3, "apr": 4, "jun": 6,
                            "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12]

/// "march 10 2027", "march 10, 2027", "10 march 2027". A two-digit year is in the 2000s.
private func monthDayYear(_ parts: [String]) -> DateComponents? {
    let p0 = parts[0].trimmingCharacters(in: CharacterSet(charactersIn: ","))
    let p1 = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: ","))
    guard let year = Int(parts[2]).map(fullYear) else { return nil }
    if let month = monthNumbers[p0], let day = Int(p1) {
        return DateComponents(year: year, month: month, day: day)
    }
    if let day = Int(p0), let month = monthNumbers[p1] {
        return DateComponents(year: year, month: month, day: day)
    }
    return nil
}

/// "2026-03-15" (a first part over 31 can only be a year) and "3/10/2027" are fixed;
/// "3/15" and "3-15" still need a year.
private func parseNumericDay(_ token: String, cal: Calendar) -> DayReference? {
    let nums = token.components(separatedBy: CharacterSet(charactersIn: "/-")).map { Int($0) }
    switch nums.count {
    case 2:
        guard let m = nums[0], let d = nums[1] else { return nil }
        return .yearless(month: m, day: d)
    case 3:
        guard let p0 = nums[0], let p1 = nums[1], let p2 = nums[2] else { return nil }
        let comps = p0 > 31
            ? DateComponents(year: p0, month: p1, day: p2)
            : DateComponents(year: fullYear(p2), month: p0, day: p1)
        return cal.date(from: comps).map(DayReference.fixed)
    default:
        return nil
    }
}

private func fullYear(_ year: Int) -> Int {
    year < 100 ? 2000 + year : year
}
