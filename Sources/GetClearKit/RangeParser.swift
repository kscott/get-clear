// RangeParser.swift
//
// Parses natural-language time range strings into ParsedRange values at a Clock.
// No Apple framework dependencies beyond Foundation — fully unit testable.
//
// Supported formats:
//   Single day:     any day phrase — "today", "friday", "march 15", "3/10/2027" … (DayPhrase.swift)
//   Spans:          "week", "month", "year", each with "this" / "next" / "last"
//   N-day window:   "7d", "30d"          (today through today+N-1)
//   Explicit range: "<day> to <day>"     (the end resolves first; a start with no year, or a
//                                         weekday, is the latest one on or before the end)
//
// Inside the night-owl window a span turns over by the Outlook: looking ahead, "this week" is
// the new week; looking back, it's the week you're still in (spec 019 FR-009a).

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

/// How a range was named, so output can say it the way the person would.
public enum RangeName: Equatable, Sendable {
    /// One day, worded by DateDisplay ("today", "Friday").
    case day
    /// A span: "this week", "next month", "last year".
    case span(String)
    /// An N-day window from today: "in the next 30 days".
    case days(Int)
}

public struct ParsedRange {
    public let start: Date
    public let end: Date
    /// True when the range covers exactly one calendar day.
    public let isSingleDay: Bool
    /// How to word the range in output; nil means show the specific dates (an explicit range,
    /// or one that could surprise).
    public let name: RangeName?

    public init(start: Date, end: Date, isSingleDay: Bool, name: RangeName? = nil) {
        self.start = start
        self.end = end
        self.isSingleDay = isSingleDay
        self.name = name
    }

    public var interval: DateInterval {
        DateInterval(start: start, end: end)
    }
}

public func parseRange(_ input: String, clock: Clock, outlook: Outlook) throws -> ParsedRange {
    let s = input.lowercased().trimmingCharacters(in: .whitespaces)
    let range = try unextendedRange(s, input: input, clock: clock, outlook: outlook)
    return extendedToNow(range, clock: clock, outlook: outlook)
}

/// Joins args after index 0 as a range string, falling back to `defaultStr`, and parses it.
public func parseRange(
    trailingArgs args: [String], default defaultStr: String, clock: Clock, outlook: Outlook
) throws -> ParsedRange {
    let str = args.count > 1 ? Array(args.dropFirst()).joined(separator: " ") : defaultStr
    return try parseRange(str, clock: clock, outlook: outlook)
}

private func unextendedRange(_ s: String, input: String, clock: Clock, outlook: Outlook) throws -> ParsedRange {
    let cal = clock.calendar

    if let toRange = s.range(of: #"\s+to\s+"#, options: .regularExpression) {
        let left = String(s[..<toRange.lowerBound]).trimmingCharacters(in: .whitespaces)
        let right = String(s[toRange.upperBound...]).trimmingCharacters(in: .whitespaces)
        return try parseExplicitRange(from: left, to: right, input: input, clock: clock, outlook: outlook)
    }

    if s.range(of: #"^\d+d$"#, options: .regularExpression) != nil {
        guard let n = Int(s.dropLast()), n > 0,
              let last = cal.date(byAdding: .day, value: n - 1, to: clock.calendarToday)
        else { throw RangeParseError.unrecognised(input) }
        return ParsedRange(start: clock.calendarToday, end: endOfDay(last, cal: cal),
                           isSingleDay: n == 1, name: n == 1 ? .day : .days(n))
    }

    if let span = Span(parsing: s) {
        guard let resolved = span.resolve(clock, outlook: outlook) else { throw RangeParseError.unrecognised(input) }
        return ParsedRange(start: resolved.start, end: resolved.end, isSingleDay: false,
                           name: resolved.isSurprising ? nil : .span(span.name))
    }

    guard let day = resolveDay(s, clock: clock, outlook: outlook) else { throw RangeParseError.unrecognised(input) }
    return ParsedRange(start: day.date, end: endOfDay(day.date, cal: cal), isSingleDay: true,
                       name: day.isSurprising ? nil : .day)
}

/// Looking back inside the window, the day you're in runs on past midnight: activity from 12:30am
/// is still Friday night to the person, so a range ending on that day ends at now instead.
private func extendedToNow(_ range: ParsedRange, clock: Clock, outlook: Outlook) -> ParsedRange {
    guard outlook == .back, clock.isInNightOwlWindow,
          clock.calendar.isDate(range.end, inSameDayAs: clock.dayYoureIn)
    else { return range }
    return ParsedRange(start: range.start, end: clock.now, isSingleDay: range.isSingleDay, name: range.name)
}

// MARK: - Explicit ranges

/// The end resolves first, as a lone date would. A start with no year, or a bare weekday, is
/// then the latest one on or before the end: "november 2 to november 4" stays in one year,
/// "december 20 to january 5" crosses into the next, and "monday to friday" said on a Wednesday
/// starts two days ago. A range that still ends before it starts is an error, never an empty window.
private func parseExplicitRange(
    from left: String, to right: String, input: String, clock: Clock, outlook: Outlook
) throws -> ParsedRange {
    let cal = clock.calendar
    guard let endRef = parseDayPhrase(right, cal: cal),
          let startRef = parseDayPhrase(left, cal: cal),
          let end = endRef.resolve(clock, outlook: outlook)?.date,
          let start = startRef.latestOccurrence(onOrBefore: end, clock: clock, outlook: outlook)
    else { throw RangeParseError.unrecognised(input) }
    let range = ParsedRange(start: cal.startOfDay(for: start), end: endOfDay(end, cal: cal), isSingleDay: false)
    guard range.start <= range.end else { throw RangeParseError.endsBeforeStart(input) }
    return range
}

// MARK: - Spans

/// "this week", "next month", "last year": a calendar unit offset from today.
struct Span: Equatable {
    enum Unit: String, CaseIterable {
        case week, month, year

        var component: Calendar.Component {
            switch self {
            case .week: .weekOfYear
            case .month: .month
            case .year: .year
            }
        }
    }

    let unit: Unit
    /// −1 last, 0 this, +1 next.
    let offset: Int

    init(unit: Unit, offset: Int) {
        self.unit = unit
        self.offset = offset
    }

    /// "week" alone means "this week".
    init?(parsing s: String) {
        let words = s.split(separator: " ").map(String.init)
        let offsets = ["this": 0, "next": 1, "last": -1]
        switch words.count {
        case 1:
            guard let unit = Unit(rawValue: words[0]) else { return nil }
            self.init(unit: unit, offset: 0)
        case 2:
            guard let offset = offsets[words[0]], let unit = Unit(rawValue: words[1]) else { return nil }
            self.init(unit: unit, offset: offset)
        default:
            return nil
        }
    }

    var name: String {
        let prefix = ["last", "this", "next"][offset + 1]
        return "\(prefix) \(unit.rawValue)"
    }

    /// `next` always counts from the day you're in, so it never skips a unit; `this` and `last`
    /// count from the outlook's today. Outside the window both todays are the same.
    func resolve(_ clock: Clock, outlook: Outlook) -> (start: Date, end: Date, isSurprising: Bool)? {
        let base = offset == 1 ? clock.dayYoureIn : clock.today(for: outlook)
        guard let bounds = bounds(from: base, cal: clock.calendar),
              let calendarReading = self.bounds(from: clock.calendarToday, cal: clock.calendar)
        else { return nil }
        return (bounds.start, bounds.end, bounds.start != calendarReading.start)
    }

    private func bounds(from base: Date, cal: Calendar) -> (start: Date, end: Date)? {
        guard let current = cal.dateInterval(of: unit.component, for: base),
              let shifted = cal.date(byAdding: unit.component, value: offset, to: current.start),
              let interval = cal.dateInterval(of: unit.component, for: shifted)
        else { return nil }
        return (interval.start, interval.end.addingTimeInterval(-1))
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

// MARK: - Helpers

private func endOfDay(_ date: Date, cal: Calendar) -> Date {
    let start = cal.startOfDay(for: date)
    return cal.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? start
}
