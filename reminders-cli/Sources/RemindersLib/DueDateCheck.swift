// DueDateCheck.swift
//
// Refuses a reminder due date or time that has already passed, before anything is saved.
// The message says what was given and, for a time, how to fix it. It never states the
// current time (spec 019 FR-017 to FR-020a).

import Foundation
import GetClearKit

/// A due date about to be saved.
struct ProposedDue {
    /// The day, with the time attached when `hasTime`.
    let date: Date
    let hasTime: Bool
    /// The time as typed ("3pm"), echoed back in the message.
    let timeText: String?
    /// True when only a time was typed and the day came from the reminder (FR-020a).
    let dayFromReminder: Bool

    init(date: Date, hasTime: Bool, timeText: String?, dayFromReminder: Bool) {
        self.date = date
        self.hasTime = hasTime
        self.timeText = timeText
        self.dayFromReminder = dayFromReminder
    }

    /// The due date as typed; `date` overrides the day when a time was merged onto the reminder's.
    init(_ pd: ParsedDate, date: Date? = nil, dayFromReminder: Bool = false) {
        self.init(date: date ?? pd.date, hasTime: pd.hasTime, timeText: pd.timeText, dayFromReminder: dayFromReminder)
    }
}

/// Throws when `due` has already passed at `clock`. A date with no time is past only once its
/// day is over, so "today" is accepted at any hour (FR-020).
func checkDueNotPassed(_ due: ProposedDue, clock: Clock) throws {
    let cal = clock.calendar
    let display = DateDisplay(clock: clock)
    guard due.hasTime else {
        guard cal.startOfDay(for: due.date) < clock.calendarToday else { return }
        throw ReminderHandlerError("\(display.day(due.date, specific: true)) has already passed.")
    }
    guard due.date <= clock.now else { return }
    let time = due.timeText ?? display.time(due.date)
    if cal.isDate(due.date, inSameDayAs: clock.calendarToday) {
        throw ReminderHandlerError("\(time) has already passed today. Use a later time, or \"tomorrow \(time)\".")
    }
    let when = display.dayAndTime(due.date, hasTime: true, specific: true)
    throw ReminderHandlerError(due.dayFromReminder
        ? "\(when) has already passed. Give a day too, like \"due friday \(time)\"."
        : "\(when) has already passed.")
}
