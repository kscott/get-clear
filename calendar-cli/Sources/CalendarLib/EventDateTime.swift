// EventDateTime.swift
//
// Parses a date/time string into structured start/end/isAllDay values for calendar add.

import Foundation
import GetClearKit

public struct EventDateTime {
    public let start: Date
    public let end: Date?
    public let isAllDay: Bool
    /// True when the day could surprise the person, so the confirmation shows the specific date.
    public let isSurprising: Bool

    public init(start: Date, end: Date?, isAllDay: Bool, isSurprising: Bool = false) {
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.isSurprising = isSurprising
    }
}

/// Parses a date/time string for `calendar add`.
///
/// Handles:
///   "march 15"              → all-day event on March 15
///   "tomorrow 2pm to 3pm"   → timed event, explicit end
///   "today 9:30am to 11am"  → timed event with minutes, explicit end
///   "monday at 2pm"         → timed event, 1-hour default duration
///   "2pm to 3pm"            → timed event today (no date prefix)
///
/// The `clock` anchors all relative date calculations; tests pin it.
private let timeTokenRegex = try! NSRegularExpression(
    pattern: #"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b"#, options: .caseInsensitive
)

public func parseEventDateTime(_ input: String, clock: Clock) -> EventDateTime? {
    let cal = clock.calendar

    let timeMatches = timeTokenRegex.matches(in: input, range: NSRange(input.startIndex..., in: input))

    func extractHourMinute(_ m: NSTextCheckingResult) -> (Int, Int)? {
        guard let hourRange = Range(m.range(at: 1), in: input),
              let hour = Int(input[hourRange]) else { return nil }
        let minute = if let minRange = Range(m.range(at: 2), in: input) { Int(input[minRange]) ?? 0 } else { 0 }
        var h = hour
        if let apRange = Range(m.range(at: 3), in: input) {
            let ap = input[apRange].lowercased()
            if ap == "pm", h < 12 { h += 12 }
            if ap == "am", h == 12 { h = 0 }
        }
        return (h, minute)
    }

    if timeMatches.isEmpty {
        // All-day: parse the entire input as a date
        let trimmed = input.lowercased().trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              let day = resolveDay(trimmed, clock: clock, outlook: .ahead) else { return nil }
        let start = day.date
        let end = cal.date(byAdding: DateComponents(day: 1, second: -1), to: start)
        return EventDateTime(start: start, end: end, isAllDay: true, isSurprising: day.isSurprising)
    }

    // Date part = everything before the first time token
    guard let firstTimeRange = Range(timeMatches[0].range, in: input) else { return nil }
    let datePart = String(input[..<firstTimeRange.lowerBound])
        .replacingOccurrences(of: #"\bat\b"#, with: "", options: .regularExpression)
        .trimmingCharacters(in: .whitespaces)

    let day: ResolvedDay
    if datePart.isEmpty {
        day = ResolvedDay(date: clock.calendarToday, isSurprising: false)
    } else {
        guard let resolved = resolveDay(datePart, clock: clock, outlook: .ahead) else { return nil }
        day = resolved
    }
    let baseDate = day.date

    guard let (startH, startM) = extractHourMinute(timeMatches[0]) else { return nil }
    var startComps = cal.dateComponents([.year, .month, .day], from: baseDate)
    startComps.hour = startH
    startComps.minute = startM
    guard let start = cal.date(from: startComps) else { return nil }

    let end: Date?
    if timeMatches.count >= 2, let (endH, endM) = extractHourMinute(timeMatches[1]) {
        var endComps = startComps
        endComps.hour = endH
        endComps.minute = endM
        end = cal.date(from: endComps)
    } else {
        end = cal.date(byAdding: .hour, value: 1, to: start)
    }

    return EventDateTime(start: start, end: end, isAllDay: false, isSurprising: day.isSurprising)
}
