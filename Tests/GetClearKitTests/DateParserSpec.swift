// DateParserSpec.swift
//
// Tests for GetClearKit DateParser — a day phrase with an optional time, at a pinned clock.
// Day forms and how they resolve are DayPhraseSpec's; reading a time is TimeOfDaySpec's.
// This spec covers what parseDate adds: putting the two together, and its flags.

import Foundation
import GetClearKit
import Testing

private let cal = testCalendar()

/// Saturday, November 28, 2026 at 4pm.
private let clock = pinnedClock(2026, 11, 28, 16)

private func pd(_ input: String) -> ParsedDate? {
    parseDate(input, clock: clock)
}

private func ymd(_ date: Date) -> DateComponents {
    cal.dateComponents([.year, .month, .day], from: date)
}

@Suite("parseDate")
struct DateParserTests {
    @Suite("hasTime flag")
    struct HasTimeFlag {
        @Test("is false for a day alone") func falseForDayOnly() {
            #expect(pd("tomorrow")?.hasTime == false)
        }

        @Test("is true when a time is given alone") func trueForTimeAlone() {
            #expect(pd("3pm")?.hasTime == true)
        }

        @Test("is true for a day combined with a time") func trueForDayAndTime() {
            #expect(pd("friday at 5pm")?.hasTime == true)
        }
    }

    @Suite("hasDate flag")
    struct HasDateFlag {
        @Test("is false for a time alone") func falseForTimeAlone() {
            #expect(pd("14:30")?.hasDate == false)
        }

        @Test("is true for a day alone") func trueForDayOnly() {
            #expect(pd("march 15")?.hasDate == true)
        }

        @Test("is true for a day combined with a time") func trueForDayAndTime() {
            #expect(pd("tomorrow 3pm")?.hasDate == true)
        }
    }

    @Suite("a day and a time together")
    struct DayAndTime {
        @Test("the time is set on the day")
        func timeOnDay() {
            let date = pd("friday at 5pm")?.date
            #expect(date.map { cal.dateComponents([.month, .day, .hour], from: $0) } == DateComponents(month: 12, day: 4, hour: 17))
        }

        @Test("a 24-hour time may follow the day")
        func twentyFourHour() {
            let date = pd("tomorrow 14:30")?.date
            #expect(date.map { cal.dateComponents([.day, .hour, .minute], from: $0) } == DateComponents(day: 29, hour: 14, minute: 30))
        }

        @Test("a day alone is set to 9am")
        func dayAloneAtNine() {
            #expect(pd("march 15").map { cal.component(.hour, from: $0.date) } == 9)
        }

        @Test("a bare time is today, the calendar day")
        func bareTimeToday() {
            #expect(pd("3pm").map { ymd($0.date) } == DateComponents(year: 2026, month: 11, day: 28))
        }

        @Test("a leading 'on' is dropped along with the time's 'at'") func onAndAt() {
            #expect(pd("on friday at 5pm")?.date == pd("friday 5pm")?.date)
        }

        @Test("a yearless date that is today stays today after its 9am default has passed")
        func yearlessTodayAfterNine() {
            let afternoon = pinnedClock(2027, 3, 15, 16)
            #expect(parseDate("march 15", clock: afternoon).map { ymd($0.date) } == DateComponents(year: 2027, month: 3, day: 15))
        }
    }

    @Suite("the time as typed")
    struct TimeText {
        @Test("a time is kept as typed, minutes and all") func minutes() {
            #expect(pd("tomorrow 3:30pm")?.timeText == "3:30pm")
        }

        @Test("a leading 'at' is dropped") func at() {
            #expect(pd("friday at 12:15am")?.timeText == "12:15am")
        }

        @Test("a date with no time has no time text") func none() {
            #expect(pd("friday")?.timeText == nil)
        }
    }

    @Suite("surprising dates")
    struct Surprising {
        @Test("a bare time is never surprising") func bareTime() {
            #expect(pd("3pm")?.isSurprising == false)
        }

        @Test("the day's surprise carries through") func weekOut() {
            #expect(pd("saturday 3pm")?.isSurprising == true)
        }
    }

    @Suite("invalid input")
    struct InvalidInput {
        @Test("returns nil when the text isn't a day") func nilForUnrecognized() {
            #expect(pd("banana") == nil)
        }

        @Test("returns nil when what's left beside the time isn't a day") func nilBesideTime() {
            #expect(pd("banana 3pm") == nil)
        }
    }
}
