// DateDisplay.swift
//
// The one way the suite shows a date or time: a friendly word ("today", "Friday") when the
// date is what anyone would assume, otherwise the specific form "Sat, Dec 5" (with the year
// when it isn't this year). Times follow the Mac's 12- or 24-hour setting.

import Foundation

public struct DateDisplay: Sendable {
    /// The command's clock: its calendar groups days the same way the display words them.
    public let clock: Clock
    /// Built once per display: a list of a few hundred rows reuses six formatters instead of
    /// building one or two per row. Never changed after init, so a display is safe to share.
    private let formatters: Formatters

    public init(clock: Clock) {
        self.clock = clock
        formatters = Formatters(calendar: clock.calendar)
    }

    /// Whole calendar days from today to `date`'s day: 0 today, 1 tomorrow, −1 yesterday.
    public func daysFromToday(_ date: Date) -> Int? {
        cal.dateComponents([.day], from: clock.calendarToday, to: cal.startOfDay(for: date)).day
    }

    private var cal: Calendar {
        clock.calendar
    }

    /// "today", "tomorrow", "yesterday", a weekday name for two to six days ahead, or the
    /// specific date. `specific` skips the friendly word, for a date that could surprise.
    public func day(_ date: Date, specific: Bool = false) -> String {
        if !specific, let word = friendlyWord(for: date) { return word }
        return format(date, isThisYear(date) ? .weekdayMonthDay : .weekdayMonthDayYear)
    }

    public func dayAndTime(_ date: Date, hasTime: Bool, specific: Bool = false) -> String {
        let dayText = day(date, specific: specific)
        return hasTime ? "\(dayText) at \(time(date))" : dayText
    }

    /// The short time style, so a Mac set to 24-hour time reads "15:00". The system's narrow
    /// no-break space before "PM" is kept: it's the correct typographic form (Ken).
    public func time(_ date: Date) -> String {
        formatters.time.string(from: date)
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
            return "\(format(r.start, .monthDayYear)) – \(format(r.end, .monthDayYear))"
        }
        let endForm: DateForm = isThisYear(r.end) ? .monthDay : .monthDayYear
        return "\(format(r.start, .monthDay)) – \(format(r.end, endForm))"
    }

    // MARK: - Private

    private func friendlyWord(for date: Date) -> String? {
        guard let days = daysFromToday(date) else { return nil }
        switch days {
        case 0: return "today"
        case 1: return "tomorrow"
        case -1: return "yesterday"
        case 2 ... 6: return format(date, .weekday)
        default: return nil
        }
    }

    private func isThisYear(_ date: Date) -> Bool {
        cal.component(.year, from: date) == cal.component(.year, from: clock.calendarToday)
    }

    private func format(_ date: Date, _ form: DateForm) -> String {
        formatters.date(form).string(from: date)
    }
}

/// The date forms the display uses, as localized-format templates.
private enum DateForm: String, CaseIterable {
    case weekdayMonthDay = "EEEMMMd" // Sat, Dec 5
    case weekdayMonthDayYear = "EEEMMMdyyyy" // Sat, Dec 5, 2027
    case monthDay = "MMMd" // Dec 5
    case monthDayYear = "MMMdyyyy" // Dec 5, 2027
    case weekday = "EEEE" // Saturday
}

/// The display's formatters, one per form, all built in init and never changed after.
/// That is what makes sharing safe: DateFormatter formats safely from any thread, but a cache
/// filled on first use is a data race, and parallel tests sharing one display crashed on it.
private final class Formatters: @unchecked Sendable {
    let time: DateFormatter
    private let byForm: [DateForm: DateFormatter]

    init(calendar: Calendar) {
        time = Self.make(calendar)
        time.timeStyle = .short
        time.dateStyle = .none
        byForm = Dictionary(uniqueKeysWithValues: DateForm.allCases.map { form in
            let f = Self.make(calendar)
            f.setLocalizedDateFormatFromTemplate(form.rawValue)
            return (form, f)
        })
    }

    /// Every form is built in init, so the lookup always finds one; `time` is never reached.
    func date(_ form: DateForm) -> DateFormatter {
        byForm[form] ?? time
    }

    private static func make(_ calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = calendar.locale ?? .current
        f.timeZone = calendar.timeZone
        return f
    }
}
