// Clock.swift
//
// One reading of "now" for a whole command, and the night-owl window: before 2am, the day
// you're in is still the previous calendar day.

import Foundation

/// Which "today" a command means just after midnight.
public enum Outlook: Sendable {
    /// Creating something, or looking at what's coming: today is the calendar day.
    case ahead
    /// Looking back over what happened (`what`, `recap`): today is the day you're in.
    case back
}

/// The time a command runs at, read once and passed to everything that resolves, checks, or
/// shows a date. Production always uses `Clock.system`; only tests build a pinned one.
public struct Clock: Sendable {
    /// The window runs from midnight until the local clock first reads this hour.
    public static let nightOwlEndHour = 2

    public let now: Date
    /// Week start, time zone, and locale all come from here.
    public let calendar: Calendar

    public init(now: Date, calendar: Calendar) {
        self.now = now
        self.calendar = calendar
    }

    public static var system: Clock {
        Clock(now: Date(), calendar: .current)
    }

    /// Wall-clock hour, so a night where 2am is skipped or repeated still ends at the first 2:00.
    public var isInNightOwlWindow: Bool {
        calendar.component(.hour, from: now) < Self.nightOwlEndHour
    }

    public var calendarToday: Date {
        calendar.startOfDay(for: now)
    }

    public var dayYoureIn: Date {
        guard isInNightOwlWindow,
              let previous = calendar.date(byAdding: .day, value: -1, to: calendarToday)
        else { return calendarToday }
        return previous
    }

    public func today(for outlook: Outlook) -> Date {
        outlook == .back ? dayYoureIn : calendarToday
    }
}
