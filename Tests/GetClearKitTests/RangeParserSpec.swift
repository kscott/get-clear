// RangeParserSpec.swift
//
// Tests for GetClearKit RangeParser — range strings into ParsedRange at a pinned clock.
// Fixtures: contracts/day-resolution.md (spec 019).

import Foundation
import GetClearKit
import Testing

private let cal = testCalendar()

/// Tuesday, November 3, 2026 at noon — the day #209 was reported.
private let nov3 = pinnedClock(2026, 11, 3)
/// Wednesday, November 4, 2026 at noon.
private let nov4 = pinnedClock(2026, 11, 4)
/// Saturday, November 28, 2026 at 4pm.
private let afternoon = pinnedClock(2026, 11, 28, 16)

private func range(_ s: String, _ clock: Clock = afternoon, _ outlook: Outlook = .ahead) throws -> ParsedRange {
    try parseRange(s, clock: clock, outlook: outlook)
}

private func sameDay(_ a: Date, _ b: Date) -> Bool {
    cal.isDate(a, inSameDayAs: b)
}

@Suite("parseRange")
struct RangeParserTests {
    @Suite("single days")
    struct SingleDays {
        @Test("'today' is today")
        func today() throws {
            #expect(try range("today").start == midnight(2026, 11, 28))
        }

        @Test("a single day is a single-day range")
        func singleDay() throws {
            #expect(try range("friday").isSingleDay)
        }

        @Test("a single day ends at 23:59:59")
        func endOfDay() throws {
            let comps = try cal.dateComponents([.hour, .minute, .second], from: range("today").end)
            #expect(comps == DateComponents(hour: 23, minute: 59, second: 59))
        }

        @Test("'next friday' resolves to the same date as 'friday'")
        func nextFriday() throws {
            #expect(try range("next friday").start == range("friday").start)
        }

        @Test("today's weekday name means next week — whoever means today says 'today'")
        func todaysWeekday() throws {
            #expect(try range("tuesday", nov3).start == midnight(2026, 11, 10))
        }

        @Test("a month and day already past this year is next year's")
        func pastMonthDay() throws {
            #expect(try range("november 2", nov3).start == midnight(2027, 11, 2))
        }

        @Test("a month and day that is today is today")
        func todaysMonthDay() throws {
            #expect(try range("nov 28").start == midnight(2026, 11, 28))
        }

        @Test("a month, day, and year is exactly that date, even in the past")
        func monthDayYear() throws {
            #expect(try range("november 2 2026", nov3).start == midnight(2026, 11, 2))
        }

        @Test("a US-style date with a year reads month first")
        func usDate() throws {
            #expect(try range("3/10/2027").start == midnight(2027, 3, 10))
        }
    }

    @Suite("names, for wording the range")
    struct Names {
        @Test("an unsurprising single day is named as a day")
        func dayName() throws {
            #expect(try range("friday").name == .day)
        }

        @Test("a surprising single day has no name, so output shows its date")
        func surprisingDay() throws {
            #expect(try range("saturday").name == nil)
        }

        @Test("a span is named as typed, with 'this' made explicit")
        func spanName() throws {
            #expect(try range("week").name == .span("this week"))
        }

        @Test("an N-day window is named by its length")
        func daysName() throws {
            #expect(try range("30d").name == .days(30))
        }

        @Test("one day as a window is named as a day")
        func oneDayName() throws {
            #expect(try range("1d").name == .day)
        }

        @Test("an explicit range has no name")
        func explicitName() throws {
            #expect(try range("nov 20 to nov 28").name == nil)
        }
    }

    @Suite("spans, outside the night-owl window")
    struct Spans {
        @Test("'this week' runs Monday to Sunday on a Monday-start calendar")
        func thisWeek() throws {
            let r = try range("this week")
            #expect([r.start, cal.startOfDay(for: r.end)] == [midnight(2026, 11, 23), midnight(2026, 11, 29)])
        }

        @Test("'week' alone is this week")
        func week() throws {
            #expect(try range("week").start == range("this week").start)
        }

        @Test("'next week' starts the Monday after")
        func nextWeek() throws {
            #expect(try range("next week").start == midnight(2026, 11, 30))
        }

        @Test("'last week' starts the Monday before")
        func lastWeek() throws {
            #expect(try range("last week").start == midnight(2026, 11, 16))
        }

        @Test("a span is not a single-day range")
        func notSingleDay() throws {
            #expect(try !range("this month").isSingleDay)
        }

        @Test("'last month' is October")
        func lastMonth() throws {
            let r = try range("last month")
            #expect([r.start, cal.startOfDay(for: r.end)] == [midnight(2026, 10, 1), midnight(2026, 10, 31)])
        }

        @Test("'next month' starts December 1")
        func nextMonth() throws {
            #expect(try range("next month").start == midnight(2026, 12, 1))
        }

        @Test("'this year' is all of 2026")
        func thisYear() throws {
            let r = try range("this year")
            #expect([r.start, cal.startOfDay(for: r.end)] == [midnight(2026, 1, 1), midnight(2026, 12, 31)])
        }

        @Test("'last year' starts January 1, 2025")
        func lastYear() throws {
            #expect(try range("last year").start == midnight(2025, 1, 1))
        }

        @Test("'year' alone is this year")
        func year() throws {
            #expect(try range("year").name == .span("this year"))
        }

        @Test("a Sunday-start calendar starts the week on Sunday")
        func sundayStart() throws {
            let sunday = pinnedClock(2026, 11, 28, 16, calendar: testCalendar(firstWeekday: 1))
            #expect(try range("this week", sunday).start == midnight(2026, 11, 22))
        }
    }

    @Suite("N-day windows")
    struct NDayWindows {
        @Test("'7d' runs from today through six days on")
        func sevenDays() throws {
            let r = try range("7d")
            #expect([r.start, cal.startOfDay(for: r.end)] == [midnight(2026, 11, 28), midnight(2026, 12, 4)])
        }

        @Test("'1d' is a single-day range")
        func oneDay() throws {
            #expect(try range("1d").isSingleDay)
        }

        @Test("'0d' is not a range")
        func zeroDays() {
            #expect(throws: RangeParseError.unrecognised("0d")) { try range("0d") }
        }
    }

    @Suite("explicit ranges — the end resolves first, the start takes its year from the end")
    struct ExplicitRangeYears {
        @Test("an explicit range is not a single-day range")
        func notSingleDay() throws {
            #expect(try !range("nov 20 to nov 28").isSingleDay)
        }

        @Test("a range that began yesterday starts this year, not next")
        func startStaysInEndsYear() throws {
            #expect(try range("november 2 to november 4", nov3).start == midnight(2026, 11, 2))
        }

        @Test("a range that began yesterday ends this year")
        func endStaysThisYear() throws {
            #expect(try sameDay(range("november 2 to november 4", nov3).end, midnight(2026, 11, 4)))
        }

        @Test("a range entirely past this year rolls both ends to next year")
        func bothEndsRoll() throws {
            #expect(try range("march 15 to march 20", nov3).start == midnight(2027, 3, 15))
        }

        @Test("a range across the new year starts in December of this year")
        func newYearStart() throws {
            #expect(try range("december 20 to january 5", nov3).start == midnight(2026, 12, 20))
        }

        @Test("a range across the new year ends in January of next year")
        func newYearEnd() throws {
            #expect(try sameDay(range("december 20 to january 5", nov3).end, midnight(2027, 1, 5)))
        }

        @Test("a range ending on today's date ends today")
        func endingToday() throws {
            #expect(try range("nov 2 to nov 3", nov3).start == midnight(2026, 11, 2))
        }

        @Test("a range through today starts this year")
        func throughToday() throws {
            #expect(try range("nov 2 to today", nov3).start == midnight(2026, 11, 2))
        }

        @Test("a start with its own year keeps it")
        func startWithYear() throws {
            #expect(try range("november 2 2025 to november 4", nov3).start == midnight(2025, 11, 2))
        }

        @Test("a range that ends before it starts is an error")
        func endsBeforeStart() {
            #expect(throws: RangeParseError.endsBeforeStart("2026-11-05 to 2026-11-02")) {
                try range("2026-11-05 to 2026-11-02", nov3)
            }
        }

        @Test("an unrecognised side makes the whole range unrecognised")
        func unrecognisedSide() {
            #expect(throws: RangeParseError.unrecognised("march 15 to banana")) {
                try range("march 15 to banana")
            }
        }
    }

    @Suite("explicit ranges — a weekday start is the latest one on or before the end")
    struct ExplicitRangeWeekdays {
        @Test("'monday to friday' said on a Wednesday starts two days ago")
        func mondayToFridayStart() throws {
            #expect(try range("monday to friday", nov4).start == midnight(2026, 11, 2))
        }

        @Test("'monday to friday' said on a Wednesday ends two days from now")
        func mondayToFridayEnd() throws {
            #expect(try sameDay(range("monday to friday", nov4).end, midnight(2026, 11, 6)))
        }

        @Test("a weekday start that is also the end's weekday starts on the end's day")
        func sameWeekday() throws {
            #expect(try range("friday to november 6", nov4).start == midnight(2026, 11, 6))
        }

        @Test("'friday to monday' said on a Wednesday starts this Friday")
        func fridayToMonday() throws {
            #expect(try range("friday to monday", nov4).start == midnight(2026, 11, 6))
        }

        @Test("'monday to saturday' said on a Saturday is next week")
        func mondayToSaturdayOnSaturday() throws {
            #expect(try range("monday to saturday").start == midnight(2026, 11, 30))
        }
    }

    @Suite("invalid input")
    struct InvalidInput {
        @Test("unrecognized input is an error naming the input")
        func unrecognized() {
            #expect(throws: RangeParseError.unrecognised("banana")) { try range("banana") }
        }

        @Test("an empty string is an error")
        func empty() {
            #expect(throws: RangeParseError.unrecognised("")) { try range("") }
        }
    }
}

@Suite("parseRange — spans at their turnover, inside the night-owl window")
struct TurnoverTests {
    /// Monday, Nov 30, 2026 at 1am: the day you're in is still Sunday, the last day of last week.
    private static let mondayOneAM = pinnedClock(2026, 11, 30, 1)
    /// Tuesday, Dec 1, 2026 at 1am: still November.
    private static let decemberOneAM = pinnedClock(2026, 12, 1, 1)
    /// Friday, Jan 1, 2027 at 1am: still New Year's Eve.
    private static let newYearOneAM = pinnedClock(2027, 1, 1, 1)

    private func start(_ s: String, _ clock: Clock, _ outlook: Outlook) throws -> Date {
        try parseRange(s, clock: clock, outlook: outlook).start
    }

    @Test("looking ahead, 'this week' is the new week")
    func thisWeekAhead() throws {
        #expect(try start("this week", Self.mondayOneAM, .ahead) == midnight(2026, 11, 30))
    }

    @Test("looking back, 'this week' is the week you're still in")
    func thisWeekBack() throws {
        #expect(try start("this week", Self.mondayOneAM, .back) == midnight(2026, 11, 23))
    }

    @Test("looking back, 'this week' runs on to now")
    func thisWeekBackEndsNow() throws {
        #expect(try parseRange("this week", clock: Self.mondayOneAM, outlook: .back).end == Self.mondayOneAM.now)
    }

    @Test("'next week' is the new week, either way, so it never skips a week")
    func nextWeek() throws {
        #expect(try [start("next week", Self.mondayOneAM, .ahead), start("next week", Self.mondayOneAM, .back)]
            == [midnight(2026, 11, 30), midnight(2026, 11, 30)])
    }

    @Test("looking ahead, 'last week' is the week just ending")
    func lastWeekAhead() throws {
        #expect(try start("last week", Self.mondayOneAM, .ahead) == midnight(2026, 11, 23))
    }

    @Test("looking back, 'last week' is the one before the week you're in")
    func lastWeekBack() throws {
        #expect(try start("last week", Self.mondayOneAM, .back) == midnight(2026, 11, 16))
    }

    @Test("at a turnover the span shows its dates, not its name")
    func turnoverUnnamed() throws {
        #expect(try parseRange("this week", clock: Self.mondayOneAM, outlook: .back).name == nil)
    }

    @Test("looking ahead on the 1st, 'next month' is December")
    func nextMonthAhead() throws {
        #expect(try start("next month", Self.decemberOneAM, .ahead) == midnight(2026, 12, 1))
    }

    @Test("looking back on the 1st, 'last month' is October")
    func lastMonthBack() throws {
        #expect(try start("last month", Self.decemberOneAM, .back) == midnight(2026, 10, 1))
    }

    @Test("looking back on New Year's Day, 'this year' is the year just ending")
    func thisYearBack() throws {
        #expect(try start("this year", Self.newYearOneAM, .back) == midnight(2026, 1, 1))
    }

    @Test("looking ahead on New Year's Day, 'this year' is the new year")
    func thisYearAhead() throws {
        #expect(try start("this year", Self.newYearOneAM, .ahead) == midnight(2027, 1, 1))
    }

    @Test("on a Sunday-start calendar, the week turns over Saturday night")
    func sundayStart() throws {
        let sundayOneAM = pinnedClock(2026, 11, 29, 1, calendar: testCalendar(firstWeekday: 1))
        #expect(try start("this week", sundayOneAM, .back) == midnight(2026, 11, 22))
    }

    @Test("on a Monday-start calendar, Saturday night into Sunday is no turnover")
    func mondayStartNoTurnover() throws {
        #expect(try start("this week", pinnedClock(2026, 11, 29, 1), .ahead) == midnight(2026, 11, 23))
    }

    @Test("an N-day window still counts from now")
    func nDays() throws {
        #expect(try start("7d", Self.mondayOneAM, .back) == midnight(2026, 11, 30))
    }
}

@Suite("parseRange(trailingArgs:default:clock:outlook:)")
struct ParseRangeTrailingArgsTests {
    @Test("uses the default when no range follows the command")
    func usesDefault() throws {
        #expect(try parseRange(trailingArgs: ["what"], default: "today", clock: afternoon, outlook: .back).isSingleDay)
    }

    @Test("joins the words after the command into one range")
    func joinsTrailingWords() throws {
        #expect(try parseRange(trailingArgs: ["what", "next", "week"], default: "today", clock: afternoon, outlook: .back)
            .name == .span("next week"))
    }
}

@Suite("RangeParseError")
struct RangeParseErrorTests {
    @Test("an unrecognised range names the input")
    func unrecognisedMessage() {
        #expect(RangeParseError.unrecognised("banana").errorDescription == "unrecognised range: banana")
    }

    @Test("a backwards range says it ends before it starts")
    func endsBeforeStartMessage() {
        #expect(RangeParseError.endsBeforeStart("friday to monday").errorDescription
            == "range ends before it starts: friday to monday")
    }
}
