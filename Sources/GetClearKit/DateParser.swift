// DateParser.swift
//
// Parses natural-language date strings into ParsedDate values: a day phrase (read by
// DayPhrase.swift) with an optional time.
// No Apple framework dependencies beyond Foundation — fully unit testable.
//
// Supported formats:
//   Any day phrase: "friday", "march 15", "3/10/2027", "yesterday" … (see DayPhrase.swift)
//   Time only:      "3pm", "14:30"       (defaults to today)
//   Combined:       "tomorrow 3pm", "friday at 5pm", "march 15 9am"
//
// When no time is specified, hasTime is false and callers should treat the
// result as a date-only value — no alarm time is implied.
// When no date is specified (time-only input), hasDate is false.

import Foundation

public struct ParsedDate {
    public let date: Date
    /// True when the input explicitly included a time ("3pm", "at 14:30", etc.)
    public let hasTime: Bool
    /// True when the input included an explicit date (day, weekday, month+day, ISO).
    /// False when the input was time-only ("3pm"), in which case date defaults to today.
    public let hasDate: Bool
    /// The time as typed ("3pm", "3:30pm"), for messages that echo it back; nil without a time.
    public let timeText: String?
    /// True when the day could surprise the person, so output shows the specific date.
    public let isSurprising: Bool

    public init(date: Date, hasTime: Bool, hasDate: Bool, timeText: String? = nil, isSurprising: Bool = false) {
        self.date = date
        self.hasTime = hasTime
        self.hasDate = hasDate
        self.timeText = timeText
        self.isSurprising = isSurprising
    }
}

/// A bare time carries an unstated `today`: the calendar day, whatever the outlook.
public func parseDate(_ input: String, clock: Clock, outlook: Outlook = .ahead) -> ParsedDate? {
    let s = input.lowercased().trimmingCharacters(in: .whitespaces)
    let cal = clock.calendar
    let extracted = extractTimeComponents(from: s)
    let dayPart = extracted.dayPart.trimmingCharacters(in: .whitespaces)

    guard let day = resolveDay(orToday: dayPart, clock: clock, outlook: outlook) else { return nil }
    var components = cal.dateComponents([.year, .month, .day], from: day.date)
    components.hour = extracted.hour
    components.minute = extracted.minute
    guard let date = cal.date(from: components) else { return nil }
    return ParsedDate(
        date: date,
        hasTime: extracted.timePart != nil,
        hasDate: !dayPart.isEmpty,
        timeText: extracted.timePart,
        isSurprising: day.isSurprising
    )
}

/// The day text with any time phrase removed, the hour/minute (9:00 when no time is present),
/// and the time as typed (nil when none found).
private struct ExtractedTime {
    let dayPart: String
    let hour: Int
    let minute: Int
    let timePart: String?
}

/// Takes the first time out of `s` ("at 5pm", "14:30"), leaving the day text.
private func extractTimeComponents(from s: String) -> ExtractedTime {
    guard let time = timeMentions(in: s).first else {
        return ExtractedTime(dayPart: s, hour: 9, minute: 0, timePart: nil)
    }
    let dayPart = s.replacingCharacters(in: time.range, with: "")
        .replacingOccurrences(of: #"\bat\b,?"#, with: "", options: .regularExpression)
        .trimmingCharacters(in: .whitespaces)
    return ExtractedTime(dayPart: dayPart, hour: time.hour, minute: time.minute, timePart: time.text)
}
