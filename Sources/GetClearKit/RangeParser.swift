// RangeParser.swift
//
// Parses natural-language time range strings into ParsedRange values.
// No Apple framework dependencies beyond Foundation — fully unit testable.
//
// Supported formats:
//   Single day:     "today", "tomorrow", "yesterday"
//   Weekday:        "monday" … "sunday"  (next occurrence; today if today matches)
//   next/this:      "next friday", "this week" etc.
//   Month + day:    "march 15", "mar 15" (rolls to next year if past)
//   Month+day+year: "march 15 2027", "march 15, 2027", "15 march 2027"
//   ISO date:       "2026-03-15"
//   Short date:     "3/15", "3-15"       (rolls to next year if past)
//   Week span:      "week", "this week", "next week", "last week"
//   Month span:     "month", "this month", "next month", "last month"
//   N-day window:   "7d", "30d"          (today through today+N-1)
//   Explicit range: "<date> to <date>"   (any two single-date expressions; the end
//                                         resolves first, and a start with no year
//                                         is the latest one on or before the end)

import Foundation

public enum RangeParseError: LocalizedError, Equatable {
    case unrecognised(String)
    case endsBeforeStart(String)

    public var errorDescription: String? {
        switch self {
        case let .unrecognised(input): "unrecognised range: \(input)"
        case let .endsBeforeStart(input): "range ends before it starts: \(input)"
        }
    }
}

public struct ParsedRange {
    public let start: Date
    public let end: Date
    /// True when the range covers exactly one calendar day.
    public let isSingleDay: Bool

    public init(start: Date, end: Date, isSingleDay: Bool) {
        self.start = start
        self.end = end
        self.isSingleDay = isSingleDay
    }

    public var interval: DateInterval {
        DateInterval(start: start, end: end)
    }
}

/// `now` exists so tests can pin the date; callers leave it at the default.
public func parseRange(_ input: String, now: Date = Date()) throws -> ParsedRange {
    let s = input.lowercased().trimmingCharacters(in: .whitespaces)
    let cal = Calendar.current

    // Explicit range: "X to Y"
    if let toRange = s.range(of: #"\s+to\s+"#, options: .regularExpression) {
        let left = String(s[..<toRange.lowerBound]).trimmingCharacters(in: .whitespaces)
        let right = String(s[toRange.upperBound...]).trimmingCharacters(in: .whitespaces)
        return try parseExplicitRange(from: left, to: right, input: input, cal: cal, now: now)
    }

    // N-day window: "7d", "30d"
    if s.range(of: #"^\d+d$"#, options: .regularExpression) != nil {
        guard let n = Int(s.dropLast()), n > 0 else { throw RangeParseError.unrecognised(input) }
        let start = cal.startOfDay(for: now)
        let end = cal.date(byAdding: .day, value: n - 1, to: start)!
        return ParsedRange(start: start, end: rangeEndOfDay(end, cal: cal), isSingleDay: n == 1)
    }

    // Strip optional "this " prefix before span keywords
    let stripped = s.replacingOccurrences(of: #"^this\s+"#, with: "", options: .regularExpression)

    switch stripped {
    case "week":
        let start = rangeWeekStart(of: now, cal: cal)
        let end = cal.date(byAdding: .day, value: 6, to: start)!
        return ParsedRange(start: start, end: rangeEndOfDay(end, cal: cal), isSingleDay: false)
    case "next week":
        let start = cal.date(byAdding: .weekOfYear, value: 1, to: rangeWeekStart(of: now, cal: cal))!
        let end = cal.date(byAdding: .day, value: 6, to: start)!
        return ParsedRange(start: start, end: rangeEndOfDay(end, cal: cal), isSingleDay: false)
    case "last week":
        let start = cal.date(byAdding: .weekOfYear, value: -1, to: rangeWeekStart(of: now, cal: cal))!
        let end = cal.date(byAdding: .day, value: 6, to: start)!
        return ParsedRange(start: start, end: rangeEndOfDay(end, cal: cal), isSingleDay: false)
    case "month":
        let (start, end) = rangeMonthBounds(of: now, cal: cal)
        return ParsedRange(start: start, end: end, isSingleDay: false)
    case "next month":
        let firstOfNext = cal.date(from: cal.dateComponents([.year, .month],
                                                            from: cal.date(byAdding: .month, value: 1, to: now)!))!
        let (_, end) = rangeMonthBounds(of: firstOfNext, cal: cal)
        return ParsedRange(start: firstOfNext, end: end, isSingleDay: false)
    case "last month":
        let firstOfLast = cal.date(from: cal.dateComponents([.year, .month],
                                                            from: cal.date(byAdding: .month, value: -1, to: now)!))!
        let (_, end) = rangeMonthBounds(of: firstOfLast, cal: cal)
        return ParsedRange(start: firstOfLast, end: end, isSingleDay: false)
    default:
        break
    }

    // Single date
    guard let date = parseSingleDate(s, cal: cal, now: now) else { throw RangeParseError.unrecognised(input) }
    return ParsedRange(start: cal.startOfDay(for: date),
                       end: rangeEndOfDay(date, cal: cal),
                       isSingleDay: true)
}

/// Parse a single date reference — used for standalone ranges and dates outside a range.
/// A date written without a year is its next occurrence, today included.
public func parseSingleDate(_ s: String, cal: Calendar, now: Date) -> Date? {
    parseDateReference(s, cal: cal, now: now)?.nextOccurrence(from: now, cal: cal)
}

/// Joins args after index 0 as a range string, falling back to `defaultStr`, and parses it.
public func parseRange(trailingArgs args: [String], default defaultStr: String) throws -> ParsedRange {
    let str = args.count > 1 ? Array(args.dropFirst()).joined(separator: " ") : defaultStr
    return try parseRange(str)
}

// MARK: - Explicit ranges

/// The end resolves first, as a lone date would. A start with no year, or a bare weekday, is
/// then the latest one on or before the end: "november 2 to november 4" stays in one year,
/// "december 20 to january 5" crosses into the next, and "monday to friday" said on a Wednesday
/// starts two days ago. A range that still ends before it starts is an error, never an empty window.
private func parseExplicitRange(
    from left: String, to right: String, input: String, cal: Calendar, now: Date
) throws -> ParsedRange {
    guard let endRef = parseDateReference(right, cal: cal, now: now),
          let startRef = parseDateReference(left, cal: cal, now: now),
          let end = endRef.nextOccurrence(from: now, cal: cal),
          let start = startRef.latestOccurrence(onOrBefore: end, cal: cal)
    else { throw RangeParseError.unrecognised(input) }
    let range = ParsedRange(start: cal.startOfDay(for: start), end: rangeEndOfDay(end, cal: cal), isSingleDay: false)
    guard range.start <= range.end else { throw RangeParseError.endsBeforeStart(input) }
    return range
}

/// One date as written: pinned to a day, a month and day still needing a year, or a weekday
/// still needing a week.
private enum DateReference {
    case fixed(Date)
    case yearless(month: Int, day: Int)
    case weekday(Int)

    /// The next occurrence on or after today — how a lone "march 15" or "friday" reads.
    func nextOccurrence(from now: Date, cal: Calendar) -> Date? {
        switch self {
        case let .fixed(date):
            return date
        case let .yearless(month, day):
            let year = cal.component(.year, from: now)
            guard let date = Self.date(year, month, day, cal) else { return nil }
            return date < cal.startOfDay(for: now) ? Self.date(year + 1, month, day, cal) : date
        case let .weekday(num):
            if cal.component(.weekday, from: now) == num { return now }
            return cal.nextDate(after: now, matching: DateComponents(weekday: num), matchingPolicy: .nextTime)
        }
    }

    /// The latest occurrence on or before `end` — how the start of "december 20 to january 5"
    /// or "monday to friday" reads.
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

private func parseDateReference(_ s: String, cal: Calendar, now: Date) -> DateReference? {
    let lower = s.lowercased().trimmingCharacters(in: .whitespaces)

    switch lower {
    case "today": return .fixed(now)
    case "tomorrow": return cal.date(byAdding: .day, value: 1, to: now).map(DateReference.fixed)
    case "yesterday": return cal.date(byAdding: .day, value: -1, to: now).map(DateReference.fixed)
    default: break
    }

    let bare = lower.replacingOccurrences(of: #"^(?:next|this)\s+"#, with: "", options: .regularExpression)
    if let num = weekdayNumbers[bare] { return .weekday(num) }

    let parts = lower.split(separator: " ").map(String.init)
    switch parts.count {
    case 2:
        guard let month = monthNumbers[parts[0]], let day = Int(parts[1]) else { return nil }
        return .yearless(month: month, day: day)
    case 3:
        var comps = DateComponents()
        guard applyMonthDayYear(parts, components: &comps) else { return nil }
        return cal.date(from: comps).map(DateReference.fixed)
    case 1:
        return parseNumericDateReference(lower, cal: cal)
    default:
        return nil
    }
}

/// "2026-03-15" and "3/10/2027" are fixed; "3/15" and "3-15" still need a year.
private func parseNumericDateReference(_ token: String, cal: Calendar) -> DateReference? {
    let nums = token.components(separatedBy: CharacterSet(charactersIn: "/-")).map { Int($0) }
    switch nums.count {
    case 3:
        guard let p0 = nums[0], let p1 = nums[1], let p2 = nums[2] else { return nil }
        return cal.date(from: numericYearMonthDay(p0, p1, p2)).map(DateReference.fixed)
    case 2:
        guard let m = nums[0], let d = nums[1] else { return nil }
        return .yearless(month: m, day: d)
    default:
        return nil
    }
}

// MARK: - Formatting

public func formatRangeDescription(_ range: ParsedRange) -> String {
    let cal = Calendar.current
    let f = DateFormatter()
    if range.isSingleDay {
        f.dateFormat = "EEEE, MMMM d"
        return f.string(from: range.start)
    }
    let startYear = cal.component(.year, from: range.start)
    let endYear = cal.component(.year, from: range.end)
    f.dateFormat = startYear == endYear ? "MMM d" : "MMM d, yyyy"
    let startStr = f.string(from: range.start)
    let endStr = f.string(from: range.end)
    return "\(startStr) – \(endStr)"
}

// MARK: - Private helpers (prefixed to avoid collisions)

private func rangeEndOfDay(_ date: Date, cal: Calendar) -> Date {
    let start = cal.startOfDay(for: date)
    return cal.date(byAdding: DateComponents(day: 1, second: -1), to: start)!
}

private func rangeWeekStart(of date: Date, cal: Calendar) -> Date {
    let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
    return cal.date(from: comps)!
}

private func rangeMonthBounds(of date: Date, cal: Calendar) -> (Date, Date) {
    let start = cal.date(from: cal.dateComponents([.year, .month], from: date))!
    let end = cal.date(byAdding: DateComponents(month: 1, second: -1), to: start)!
    return (start, rangeEndOfDay(end, cal: cal))
}
