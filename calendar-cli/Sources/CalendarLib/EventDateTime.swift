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
///   "friday 14:30"          → timed event, 24-hour time
///   "2pm to 3pm"            → timed event today (no date prefix)
///
/// The `clock` anchors all relative date calculations; tests pin it.
public func parseEventDateTime(_ input: String, clock: Clock) -> EventDateTime? {
    let cal = clock.calendar
    let timeMatches = timeMentions(in: input)

    if timeMatches.isEmpty {
        // All-day: parse the entire input as a date
        let trimmed = input.lowercased().trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              let day = resolveDay(trimmed, clock: clock, outlook: .ahead) else { return nil }
        let start = day.date
        let end = cal.date(byAdding: DateComponents(day: 1, second: -1), to: start)
        return EventDateTime(start: start, end: end, isAllDay: true, isSurprising: day.isSurprising)
    }

    // Date part = everything before the first time
    let datePart = String(input[..<timeMatches[0].range.lowerBound])
        .replacingOccurrences(of: #"\bat\b"#, with: "", options: .regularExpression)
        .trimmingCharacters(in: .whitespaces)

    guard let day = resolveDay(orToday: datePart, clock: clock, outlook: .ahead) else { return nil }
    var startComps = cal.dateComponents([.year, .month, .day], from: day.date)
    startComps.hour = timeMatches[0].hour
    startComps.minute = timeMatches[0].minute
    guard let start = cal.date(from: startComps) else { return nil }

    let end: Date?
    if timeMatches.count >= 2 {
        var endComps = startComps
        endComps.hour = timeMatches[1].hour
        endComps.minute = timeMatches[1].minute
        end = cal.date(from: endComps)
    } else {
        end = cal.date(byAdding: .hour, value: 1, to: start)
    }

    return EventDateTime(start: start, end: end, isAllDay: false, isSurprising: day.isSurprising)
}
