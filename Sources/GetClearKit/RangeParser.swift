// RangeParser.swift
//
// Parses natural-language time range strings into ParsedRange values.
// No Apple framework dependencies beyond Foundation — fully unit testable.
//
// Supported formats:
//   Single day:     any day phrase — "today", "friday", "march 15", "3/10/2027" … (see
//                   DayPhrase.swift; a weekday or yearless date is the next one after today)
//   Week span:      "week", "this week", "next week", "last week"
//   Month span:     "month", "this month", "next month", "last month"
//   N-day window:   "7d", "30d"          (today through today+N-1)
//   Explicit range: "<day> to <day>"     (the end resolves first; a start with no year, or a
//                                         weekday, is the latest one on or before the end)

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

/// Parse a single day phrase (see DayPhrase.swift) — used for standalone ranges and dates
/// outside a range. A weekday or a date with no year is the next one after today.
public func parseSingleDate(_ s: String, cal: Calendar, now: Date) -> Date? {
    parseDayPhrase(s, cal: cal, now: now)?.nextOccurrence(after: now, cal: cal)
}

/// Joins args after index 0 as a range string, falling back to `defaultStr`, and parses it.
public func parseRange(trailingArgs args: [String], default defaultStr: String) throws -> ParsedRange {
    let str = args.count > 1 ? Array(args.dropFirst()).joined(separator: " ") : defaultStr
    return try parseRange(str)
}

// MARK: - Explicit ranges

/// The end resolves first, as a lone date would — so a range ending on today's date is next
/// year's, and "through today" is written "to today". A start with no year, or a bare weekday,
/// is then the latest one on or before the end: "november 2 to november 4" stays in one year,
/// "december 20 to january 5" crosses into the next, and "monday to friday" said on a Wednesday
/// starts two days ago. A range that still ends before it starts is an error, never an empty window.
private func parseExplicitRange(
    from left: String, to right: String, input: String, cal: Calendar, now: Date
) throws -> ParsedRange {
    guard let endRef = parseDayPhrase(right, cal: cal, now: now),
          let startRef = parseDayPhrase(left, cal: cal, now: now),
          let end = endRef.nextOccurrence(after: now, cal: cal),
          let start = startRef.latestOccurrence(onOrBefore: end, cal: cal)
    else { throw RangeParseError.unrecognised(input) }
    let range = ParsedRange(start: cal.startOfDay(for: start), end: rangeEndOfDay(end, cal: cal), isSingleDay: false)
    guard range.start <= range.end else { throw RangeParseError.endsBeforeStart(input) }
    return range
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
