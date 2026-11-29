// DueDateCheckSpec.swift
//
// Tests for RemindersLib DueDateCheck — a reminder is never saved due in the past.
// Fixtures: contracts/refusals.md (spec 019).

import Foundation
import GetClearKit
@testable import RemindersLib
import Testing

/// Saturday, November 28, 2026 at 4:02pm.
private let clock = pinnedClock(2026, 11, 28, 16, 2)

private func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 11) -> Date {
    pinnedClock(2026, month, day, hour, minute).now
}

private func refusal(_ due: ProposedDue, at clock: Clock = clock) -> String? {
    do {
        try checkDueNotPassed(due, clock: clock)
        return nil
    } catch let error as ReminderHandlerError {
        return error.message
    } catch {
        return "unexpected \(error)"
    }
}

@Suite("checkDueNotPassed")
struct DueDateCheckTests {
    @Suite("refused")
    struct Refused {
        @Test("a time already past today names the time and the fix")
        func pastTimeToday() {
            let due = ProposedDue(date: at(28, 15), hasTime: true, timeText: "3pm", dayFromReminder: false)
            #expect(refusal(due) == #"3pm has already passed today. Use a later time, or "tomorrow 3pm"."#)
        }

        @Test("the time is echoed as typed")
        func timeAsTyped() {
            let due = ProposedDue(date: at(28, 15, 30), hasTime: true, timeText: "3:30pm", dayFromReminder: false)
            #expect(refusal(due) == #"3:30pm has already passed today. Use a later time, or "tomorrow 3:30pm"."#)
        }

        @Test("a past day with no time names the day")
        func pastDay() {
            let due = ProposedDue(date: at(27, 0), hasTime: false, timeText: nil, dayFromReminder: false)
            #expect(refusal(due) == "Fri, Nov 27 has already passed.")
        }

        @Test("a typed past day with a time names both")
        func pastDayAndTime() {
            let due = ProposedDue(date: at(27, 15), hasTime: true, timeText: "3pm", dayFromReminder: false)
            #expect(refusal(due) == "Fri, Nov 27 at 3:00\u{202F}PM has already passed.")
        }

        @Test("a time moved onto an overdue reminder's day names the full date and asks for a day")
        func overdueReminderDay() {
            let due = ProposedDue(date: at(26, 15), hasTime: true, timeText: "3pm", dayFromReminder: true)
            #expect(refusal(due) == "Thu, Nov 26 at 3:00\u{202F}PM has already passed. Give a day too, like \"due friday 3pm\".")
        }

        @Test("a time moved onto a reminder due today reads as a time already past today")
        func reminderDueToday() {
            let due = ProposedDue(date: at(28, 15), hasTime: true, timeText: "3pm", dayFromReminder: true)
            #expect(refusal(due) == #"3pm has already passed today. Use a later time, or "tomorrow 3pm"."#)
        }

        @Test("just after midnight, a time earlier tonight is past")
        func afterMidnight() {
            let due = ProposedDue(date: at(28, 0, 15), hasTime: true, timeText: "12:15am", dayFromReminder: false)
            #expect(refusal(due, at: pinnedClock(2026, 11, 28, 0, 30))
                == #"12:15am has already passed today. Use a later time, or "tomorrow 12:15am"."#)
        }
    }

    @Suite("accepted")
    struct Accepted {
        @Test("today with no time is not yet past, at any hour")
        func todayDateOnly() {
            let due = ProposedDue(date: at(28, 0), hasTime: false, timeText: nil, dayFromReminder: false)
            #expect(refusal(due, at: pinnedClock(2026, 11, 28, 23, 59)) == nil)
        }

        @Test("a later time today is accepted")
        func laterToday() {
            let due = ProposedDue(date: at(28, 17), hasTime: true, timeText: "5pm", dayFromReminder: false)
            #expect(refusal(due) == nil)
        }

        @Test("a future day is accepted")
        func futureDay() {
            let due = ProposedDue(date: at(4, 15, month: 12), hasTime: true, timeText: "3pm", dayFromReminder: true)
            #expect(refusal(due) == nil)
        }
    }
}
