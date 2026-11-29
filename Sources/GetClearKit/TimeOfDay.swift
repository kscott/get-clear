// TimeOfDay.swift
//
// Finds the times written in a string: "3pm", "3:30 pm", "12am", and 24-hour "14:30". The
// one time reader for the suite, so `reminders add … friday 14:30` and `calendar add …
// friday 14:30` read the same.

import Foundation

/// A time as written in some text, and the hour and minute it means.
public struct TimeMention: Equatable {
    /// Where the time sits in the text it was found in.
    public let range: Range<String.Index>
    /// 0–23.
    public let hour: Int
    public let minute: Int
    /// The time as typed, for messages that echo it back.
    public let text: String
}

/// 12-hour times need am or pm ("3pm", "3:30 pm"); 24-hour times need the colon ("14:30"),
/// so a bare number like the 15 in "march 15" is never read as a time.
private let timeRegex = try? NSRegularExpression(
    pattern: #"\b(?:(1[0-2]|0?[1-9])(?::([0-5]\d))?\s*(am|pm)|([01]?\d|2[0-3]):([0-5]\d))\b"#,
    options: .caseInsensitive
)

/// Every time in `s`, in order.
public func timeMentions(in s: String) -> [TimeMention] {
    let ns = s as NSString
    func group(_ m: NSTextCheckingResult, _ i: Int) -> String? {
        m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i))
    }
    return (timeRegex?.matches(in: s, range: NSRange(s.startIndex..., in: s)) ?? []).compactMap { m in
        guard let range = Range(m.range, in: s) else { return nil }
        let hour: Int
        let minute: Int
        if let twelve = group(m, 1).flatMap(Int.init), let meridiem = group(m, 3)?.lowercased() {
            hour = twelve % 12 + (meridiem == "pm" ? 12 : 0)
            minute = group(m, 2).flatMap(Int.init) ?? 0
        } else if let h = group(m, 4).flatMap(Int.init), let min = group(m, 5).flatMap(Int.init) {
            hour = h
            minute = min
        } else {
            return nil
        }
        return TimeMention(range: range, hour: hour, minute: minute, text: String(s[range]))
    }
}
