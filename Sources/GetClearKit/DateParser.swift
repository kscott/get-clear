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

    let day: ResolvedDay
    if dayPart.isEmpty {
        day = ResolvedDay(date: clock.calendarToday, isSurprising: false)
    } else {
        guard let resolved = resolveDay(dayPart, clock: clock, outlook: outlook) else { return nil }
        day = resolved
    }
    var components = cal.dateComponents([.year, .month, .day], from: day.date)
    components.hour = extracted.hour
    components.minute = extracted.minute
    guard let date = cal.date(from: components) else { return nil }
    return ParsedDate(
        date: date,
        hasTime: extracted.timePart != nil,
        hasDate: !dayPart.isEmpty,
        timeText: extracted.timePart.map { $0.replacingOccurrences(of: #"^at\s+"#, with: "", options: .regularExpression) },
        isSurprising: day.isSurprising
    )
}

/// The day text with any time phrase removed, the resolved hour/minute (defaulting to 9:00 when
/// no time is present or parseable), and the raw matched time substring (nil when none found).
private struct ExtractedTime {
    let dayPart: String
    let hour: Int
    let minute: Int
    let timePart: String?
}

/// Extracts an "at 5pm" / "14:30" style time from `s`.
private func extractTimeComponents(from s: String) -> ExtractedTime {
    let timePatterns = [
        #"(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)"#,
        #"(?:at\s+)?(\d{1,2}):(\d{2})$"#
    ]

    var dayPart = s
    var timePart: String?

    for pattern in timePatterns {
        if let range = s.range(of: pattern, options: .regularExpression) {
            timePart = String(s[range])
            dayPart = s.replacingCharacters(in: range, with: "")
                .trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: #"\bat\b,?"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            break
        }
    }

    var hour = 9
    var minute = 0
    if let timePart {
        let tp = timePart.replacingOccurrences(of: "at ", with: "")
        if let numRegex = try? NSRegularExpression(pattern: #"(\d{1,2})(?::(\d{2}))?\s*(am|pm)?"#),
           let match = numRegex.firstMatch(in: tp, range: NSRange(tp.startIndex..., in: tp))
        {
            let h = Int((tp as NSString).substring(with: match.range(at: 1))) ?? 9
            let m = match.range(at: 2).location != NSNotFound
                ? Int((tp as NSString).substring(with: match.range(at: 2))) ?? 0 : 0
            let ampm = match.range(at: 3).location != NSNotFound
                ? (tp as NSString).substring(with: match.range(at: 3)) : ""
            hour = ampm == "pm" && h < 12 ? h + 12 : ampm == "am" && h == 12 ? 0 : h
            minute = m
        }
    }
    return ExtractedTime(dayPart: dayPart, hour: hour, minute: minute, timePart: timePart)
}

public func formatDate(_ date: Date, showTime: Bool) -> String {
    let f = DateFormatter()
    f.dateStyle = .medium
    f.timeStyle = showTime ? .short : .none
    return f.string(from: date)
}
