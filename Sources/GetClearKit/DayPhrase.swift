// DayPhrase.swift
//
// Reads one day phrase into a DayReference and resolves it against a Clock. The single date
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
// Outside the night-owl window: a weekday means the next one after today; a date with no year
// means this year's if it's today or later, otherwise next year's. Inside the window (before
// 2am) both count from the day you're in, and `today` depends on the Outlook (see Clock).

import Foundation

/// A day as written: pinned to a date, a month and day still needing a year, a weekday still
/// needing a week, or a day counted from today.
enum DayReference: Equatable {
    case fixed(Date)
    case yearless(month: Int, day: Int)
    case weekday(Int)
    /// today 0, tomorrow +1, yesterday −1: kept as a phrase so the Outlook can decide which
    /// "today" it counts from.
    case relative(Int)

    /// The day this reference means when said at `clock`, looking `outlook`.
    func resolve(_ clock: Clock, outlook: Outlook) -> ResolvedDay? {
        let cal = clock.calendar
        switch self {
        case let .fixed(date):
            return ResolvedDay(date: cal.startOfDay(for: date), isSurprising: true)
        case let .relative(offset):
            let base = offset == 0 ? clock.today(for: outlook) : clock.dayYoureIn
            guard let date = cal.date(byAdding: .day, value: offset, to: base),
                  let calendarReading = cal.date(byAdding: .day, value: offset, to: clock.calendarToday)
            else { return nil }
            return ResolvedDay(date: date, isSurprising: date != calendarReading)
        case let .weekday(num):
            guard let date = Self.nextWeekday(num, after: clock.dayYoureIn, cal),
                  let calendarReading = Self.nextWeekday(num, after: clock.calendarToday, cal),
                  let daysOut = cal.dateComponents([.day], from: clock.calendarToday, to: date).day
            else { return nil }
            return ResolvedDay(date: date, isSurprising: date != calendarReading || daysOut >= 7)
        case let .yearless(month, day):
            let anchor = clock.dayYoureIn
            let year = cal.component(.year, from: anchor)
            guard let thisYear = Self.date(year, month, day, cal) else { return nil }
            let date = thisYear >= anchor ? thisYear : Self.date(year + 1, month, day, cal)
            return date.map { ResolvedDay(date: $0, isSurprising: true) }
        }
    }

    /// The latest one on or before `end`. This is how the start of a range reads, so
    /// "december 20 to january 5" crosses the new year and "monday to friday" said on a
    /// Wednesday starts two days ago.
    func latestOccurrence(onOrBefore end: Date, clock: Clock, outlook: Outlook) -> Date? {
        let cal = clock.calendar
        switch self {
        case .fixed, .relative:
            return resolve(clock, outlook: outlook)?.date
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

    private static func nextWeekday(_ num: Int, after day: Date, _ cal: Calendar) -> Date? {
        cal.nextDate(after: day, matching: DateComponents(weekday: num), matchingPolicy: .nextTime)
    }
}

/// A day resolved from what someone typed.
public struct ResolvedDay: Equatable, Sendable {
    /// Midnight of the resolved day; a time, if any, is attached by the caller.
    public let date: Date
    /// True when the day could surprise the person (the window moved it, it landed a week or a
    /// year out, or they typed a specific date), so output shows the specific date, not a word.
    public let isSurprising: Bool

    public init(date: Date, isSurprising: Bool) {
        self.date = date
        self.isSurprising = isSurprising
    }
}

/// Reads `s` as a day phrase and resolves it at `clock`, or nil when it isn't one.
public func resolveDay(_ s: String, clock: Clock, outlook: Outlook) -> ResolvedDay? {
    parseDayPhrase(s, cal: clock.calendar)?.resolve(clock, outlook: outlook)
}

/// Like `resolveDay`, but no day at all means today, the calendar day: a bare time carries an
/// unstated "today" (spec 019 FR-019).
public func resolveDay(orToday s: String, clock: Clock, outlook: Outlook) -> ResolvedDay? {
    s.trimmingCharacters(in: .whitespaces).isEmpty
        ? ResolvedDay(date: clock.calendarToday, isSurprising: false)
        : resolveDay(s, clock: clock, outlook: outlook)
}

/// Reads a day phrase, or nil when it isn't one. Relative days stay relative; the caller
/// resolves them against a Clock.
func parseDayPhrase(_ s: String, cal: Calendar) -> DayReference? {
    let lower = s.lowercased().trimmingCharacters(in: .whitespaces)
        .replacingOccurrences(of: #"^on\s+"#, with: "", options: .regularExpression)

    switch lower {
    case "today": return .relative(0)
    case "tomorrow": return .relative(1)
    case "yesterday": return .relative(-1)
    default: break
    }

    let bare = lower.replacingOccurrences(of: #"^(?:next|this)\s+"#, with: "", options: .regularExpression)
    if let num = WeekdayNames.number(bare) { return .weekday(num) }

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

/// The weekday names the suite reads, numbered as `Calendar` and EventKit number them (1 = Sunday).
public enum WeekdayNames {
    public static let all = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    /// "monday" → 2; nil for anything that isn't a weekday name.
    public static func number(_ name: String) -> Int? {
        all.firstIndex(of: name).map { $0 + 1 }
    }

    /// 2 → "monday"; nil outside 1–7.
    public static func name(_ number: Int) -> String? {
        all.indices.contains(number - 1) ? all[number - 1] : nil
    }

    /// The names as regex alternatives: "sunday|monday|…".
    public static let pattern = all.joined(separator: "|")
}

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
