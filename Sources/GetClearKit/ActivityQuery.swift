// ActivityQuery.swift
//
// The one way `what` and `recap` resolve their range and read the activity log: looking back,
// so just after midnight the default range is the day you're still in.

import Foundation

/// What a `what` / `recap` query found: the range searched, its entries, and the day shown.
public struct ActivityResult {
    public let range: ParsedRange
    public let entries: [ActivityLogEntry]
    /// For a single day, the day whose entries are shown. It differs from `range.start` only when
    /// the last-active-day fallback (spec 001 FR-018) substituted a recent session.
    public let dayShown: Date?
    /// True when the day shown is the calendar day, which needs no header.
    public let isCalendarToday: Bool
    /// True when the day shown should be named by its date: the window moved it, or the fallback
    /// substituted it. Decided here, once, so every formatter agrees (spec 019 FR-002).
    public let dayShownIsSurprising: Bool

    /// Derives both flags from `clock`, so every result (and every test) follows one rule.
    public init(range: ParsedRange, entries: [ActivityLogEntry], dayShown: Date?, clock: Clock) {
        let cal = clock.calendar
        self.range = range
        self.entries = entries
        self.dayShown = dayShown
        isCalendarToday = dayShown.map { cal.isDate($0, inSameDayAs: clock.calendarToday) } ?? false
        let substituted = dayShown.map { !cal.isDate($0, inSameDayAs: range.start) } ?? false
        dayShownIsSurprising = range.name == nil || substituted
    }

    /// The span shown: the range's search span, or the whole substituted day when the fallback
    /// chose a recent session instead. Recap gathers calendar and reminders over this.
    public func span(calendar cal: Calendar) -> ClosedRange<Date> {
        guard let day = dayShown, !cal.isDate(day, inSameDayAs: range.start),
              let next = cal.date(byAdding: .day, value: 1, to: day)
        else { return range.start ... range.searchEnd }
        return day ... next.addingTimeInterval(-1)
    }
}

public enum ActivityQuery {
    /// `what` arguments as typed: everything after the command word is the range, or none.
    public static func resolve(
        trailingArgs args: [String], tool: String?, clock: Clock, baseDirectory: URL? = nil
    ) throws -> ActivityResult {
        let rangeText = args.count > 1 ? args.dropFirst().joined(separator: " ") : nil
        return try resolve(rangeText: rangeText, tool: tool, clock: clock, baseDirectory: baseDirectory)
    }

    /// Resolves `rangeText` (nil means today) looking back, and reads the log. The fallback to a
    /// recent session applies only to the day you're in, as it always did for "today".
    public static func resolve(
        rangeText: String?, tool: String?, clock: Clock, baseDirectory: URL? = nil
    ) throws -> ActivityResult {
        let cal = clock.calendar
        let range = try parseRange(rangeText ?? "today", clock: clock, outlook: .back)
        let span = range.start ... range.searchEnd
        guard range.isSingleDay, cal.isDate(range.start, inSameDayAs: clock.dayYoureIn) else {
            let entries = ActivityLogReader.entries(in: span, tool: tool, baseDirectory: baseDirectory)
            return ActivityResult(range: range, entries: entries, dayShown: range.isSingleDay ? range.start : nil, clock: clock)
        }
        let shown = ActivityLogReader.entriesForDisplay(in: span, tool: tool, now: clock.now, baseDirectory: baseDirectory)
        return ActivityResult(range: range, entries: shown.entries, dayShown: cal.startOfDay(for: shown.dateUsed), clock: clock)
    }
}
