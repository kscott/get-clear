// DateDisplay.swift
//
// The one way the suite shows a date or time: a friendly word ("today", "Friday") when the
// date is what anyone would assume, otherwise the specific form "Sat, Dec 5" (with the year
// when it isn't this year). Times follow the Mac's 12- or 24-hour setting.

import Foundation

public struct DateDisplay: Sendable {
    /// The command's clock: its calendar groups days the same way the display words them.
    public let clock: Clock

    public init(clock: Clock) {
        self.clock = clock
    }

    private var cal: Calendar {
        clock.calendar
    }

    /// "today", "tomorrow", "yesterday", a weekday name for two to six days ahead, or the
    /// specific date. `specific` skips the friendly word, for a date that could surprise.
    public func day(_ date: Date, specific: Bool = false) -> String {
        if !specific, let word = friendlyWord(for: date) { return word }
        return format(date, template: isThisYear(date) ? "EEEMMMd" : "EEEMMMdyyyy")
    }

    public func dayAndTime(_ date: Date, hasTime: Bool, specific: Bool = false) -> String {
        let dayText = day(date, specific: specific)
        return hasTime ? "\(dayText) at \(time(date))" : dayText
    }

    /// The short time style, so a Mac set to 24-hour time reads "15:00". The system's narrow
    /// no-break space before "PM" is kept: it's the correct typographic form (Ken).
    public func time(_ date: Date) -> String {
        let f = formatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f.string(from: date)
    }

    /// A day as a heading: the same words as `day`, starting with a capital.
    public func header(_ date: Date, specific: Bool = false) -> String {
        let text = day(date, specific: specific)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// A range by its name when it has one ("this week", "in the next 30 days", "Friday"),
    /// otherwise its specific dates without weekdays: "Nov 20 – Nov 28", the year once after
    /// the end when both ends share a year that isn't this one, and on both ends across years.
    public func range(_ r: ParsedRange) -> String {
        switch r.name {
        case .day: return day(r.start)
        case let .span(name): return name
        case let .days(n): return "in the next \(n) days"
        case nil: break
        }
        if r.isSingleDay { return day(r.start, specific: true) }
        let startYear = cal.component(.year, from: r.start)
        let endYear = cal.component(.year, from: r.end)
        if startYear != endYear {
            return "\(format(r.start, template: "MMMdyyyy")) – \(format(r.end, template: "MMMdyyyy"))"
        }
        let endTemplate = isThisYear(r.end) ? "MMMd" : "MMMdyyyy"
        return "\(format(r.start, template: "MMMd")) – \(format(r.end, template: endTemplate))"
    }

    // MARK: - Private

    private func friendlyWord(for date: Date) -> String? {
        guard let days = cal.dateComponents([.day], from: clock.calendarToday, to: cal.startOfDay(for: date)).day
        else { return nil }
        switch days {
        case 0: return "today"
        case 1: return "tomorrow"
        case -1: return "yesterday"
        case 2 ... 6: return format(date, template: "EEEE")
        default: return nil
        }
    }

    private func isThisYear(_ date: Date) -> Bool {
        cal.component(.year, from: date) == cal.component(.year, from: clock.calendarToday)
    }

    private func format(_ date: Date, template: String) -> String {
        let f = formatter()
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: date)
    }

    private func formatter() -> DateFormatter {
        let f = DateFormatter()
        f.calendar = cal
        f.locale = cal.locale ?? .current
        f.timeZone = cal.timeZone
        return f
    }
}
