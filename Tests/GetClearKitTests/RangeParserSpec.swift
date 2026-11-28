// RangeParserSpec.swift
//
// Tests for GetClearKit RangeParser — date range string parsing into ParsedRange.

import Foundation
import GetClearKit
import Testing

private let cal = Calendar.current

private func sameDay(_ a: Date, _ b: Date) -> Bool {
    cal.isDate(a, inSameDayAs: b)
}

private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
    try #require(cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
}

/// Tuesday, November 3, 2026 at noon — the day #209 was reported.
private func nov3() throws -> Date {
    try day(2026, 11, 3, hour: 12)
}

@Suite("parseRange")
struct RangeParserTests {
    @Suite("single-day shorthands")
    struct SingleDayShorthands {
        @Test("'today' resolves to today")
        func todayResolvesToToday() throws {
            #expect(try sameDay(parseRange("today").start, Date()))
        }

        @Test("'today' is a single-day range")
        func todayIsSingleDay() throws {
            #expect(try parseRange("today").isSingleDay)
        }

        @Test("'today' end is also today")
        func todayEndIsToday() throws {
            #expect(try sameDay(parseRange("today").end, Date()))
        }

        @Test("'tomorrow' resolves to tomorrow")
        func tomorrowResolvesToTomorrow() throws {
            let expected = try #require(cal.date(byAdding: .day, value: 1, to: Date()))
            #expect(try sameDay(parseRange("tomorrow").start, expected))
        }

        @Test("'yesterday' resolves to yesterday")
        func yesterdayResolvesToYesterday() throws {
            let expected = try #require(cal.date(byAdding: .day, value: -1, to: Date()))
            #expect(try sameDay(parseRange("yesterday").start, expected))
        }
    }

    @Suite("weekday names")
    struct WeekdayNames {
        let days = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

        @Test("each weekday resolves to a current or future date")
        func eachWeekdayCurrentOrFuture() throws {
            for day in days {
                #expect(try parseRange(day).start >= cal.startOfDay(for: Date()))
            }
        }

        @Test("each weekday is a single-day range")
        func eachWeekdaySingleDay() throws {
            for day in days {
                #expect(try parseRange(day).isSingleDay)
            }
        }

        @Test("'next friday' resolves to the same date as 'friday'")
        func nextFridayEqualsFriday() throws {
            #expect(try parseRange("next friday").start == parseRange("friday").start)
        }

        @Test("today's weekday name resolves to today")
        func todaysWeekdayIsToday() throws {
            #expect(try sameDay(parseRange("tuesday", now: nov3()).start, nov3()))
        }
    }

    @Suite("specific dates — month and day")
    struct MonthAndDay {
        @Test("'march 15' resolves to month 3")
        func march15Month() throws {
            #expect(try cal.component(.month, from: parseRange("march 15").start) == 3)
        }

        @Test("'march 15' resolves to day 15")
        func march15Day() throws {
            #expect(try cal.component(.day, from: parseRange("march 15").start) == 15)
        }

        @Test("'march 15' is a single-day range")
        func march15SingleDay() throws {
            #expect(try parseRange("march 15").isSingleDay)
        }

        @Test("a month and day already past this year rolls forward to next year")
        func pastMonthDayRollsForward() throws {
            #expect(try parseRange("november 2", now: nov3()).start == day(2027, 11, 2))
        }

        @Test("a month and day later this year stays in this year")
        func laterMonthDayStays() throws {
            #expect(try parseRange("november 4", now: nov3()).start == day(2026, 11, 4))
        }
    }

    @Suite("specific dates — month, day, and year")
    struct MonthDayYear {
        @Test("a month, day, and year resolves to exactly that date, even in the past")
        func monthDayYear() throws {
            #expect(try parseRange("november 2 2026", now: nov3()).start == day(2026, 11, 2))
        }
    }

    @Suite("specific dates — ISO format")
    struct IsoFormat {
        @Test("'2026-03-15' resolves to March 15, 2026")
        func isoDate() throws {
            #expect(try parseRange("2026-03-15").start == day(2026, 3, 15))
        }

        @Test("'2026-03-15' is a single-day range")
        func isoSingleDay() throws {
            #expect(try parseRange("2026-03-15").isSingleDay)
        }

        @Test("a US-style date with a year reads month first")
        func usDate() throws {
            #expect(try parseRange("3/10/2027").start == day(2027, 3, 10))
        }
    }

    @Suite("specific dates — short numeric format")
    struct ShortNumericFormat {
        @Test("'3/15' resolves to March 15")
        func shortDate() throws {
            #expect(try parseRange("3/15", now: nov3()).start == day(2027, 3, 15))
        }

        @Test("'3/15' is a single-day range")
        func shortSingleDay() throws {
            #expect(try parseRange("3/15").isSingleDay)
        }
    }

    @Suite("week spans")
    struct WeekSpans {
        @Test("'week' is not a single-day range")
        func weekNotSingleDay() throws {
            #expect(try !parseRange("week").isSingleDay)
        }

        @Test("'week' start is on or before today")
        func weekStartBeforeToday() throws {
            #expect(try parseRange("week").start <= Date())
        }

        @Test("'week' end is on or after today")
        func weekEndAfterToday() throws {
            #expect(try parseRange("week").end >= Date())
        }

        @Test("'this week' equals 'week'")
        func thisWeekEqualsWeek() throws {
            #expect(try parseRange("this week").start == parseRange("week").start)
        }

        @Test("'next week' starts after this week ends")
        func nextWeekAfterThisWeek() throws {
            #expect(try parseRange("next week").start > parseRange("week").end)
        }

        @Test("'last week' ends before this week starts")
        func lastWeekBeforeThisWeek() throws {
            #expect(try parseRange("last week").end < parseRange("week").start)
        }
    }

    @Suite("month spans")
    struct MonthSpans {
        @Test("'month' is not a single-day range")
        func monthNotSingleDay() throws {
            #expect(try !parseRange("month").isSingleDay)
        }

        @Test("'month' starts on the 1st")
        func monthStartsOnFirst() throws {
            #expect(try cal.component(.day, from: parseRange("month").start) == 1)
        }

        @Test("'this month' equals 'month'")
        func thisMonthEqualsMonth() throws {
            #expect(try parseRange("this month").start == parseRange("month").start)
        }

        @Test("'next month' starts after this month ends")
        func nextMonthAfterThisMonth() throws {
            #expect(try parseRange("next month").start > parseRange("month").end)
        }

        @Test("'last month' ends before this month starts")
        func lastMonthBeforeThisMonth() throws {
            #expect(try parseRange("last month").end < parseRange("month").start)
        }
    }

    @Suite("N-day windows")
    struct NDayWindows {
        @Test("'7d' is not a single-day range")
        func sevenDNotSingleDay() throws {
            #expect(try !parseRange("7d").isSingleDay)
        }

        @Test("'7d' starts today")
        func sevenDStartsToday() throws {
            #expect(try sameDay(parseRange("7d").start, Date()))
        }

        @Test("'7d' spans 7 calendar days")
        func sevenDSpansSevenDays() throws {
            let r = try parseRange("7d")
            #expect(cal.dateComponents([.day], from: r.start, to: r.end).day == 6)
        }

        @Test("'1d' is a single-day range")
        func oneDSingleDay() throws {
            #expect(try parseRange("1d").isSingleDay)
        }

        @Test("'0d' is not a range")
        func zeroDays() {
            #expect(throws: RangeParseError.unrecognised("0d")) { try parseRange("0d") }
        }
    }

    @Suite("explicit ranges")
    struct ExplicitRanges {
        @Test("an explicit range is not a single-day range")
        func explicitNotSingleDay() throws {
            #expect(try !parseRange("march 15 to march 20").isSingleDay)
        }

        @Test("'today to friday' starts today")
        func todayToFridayStartsToday() throws {
            #expect(try sameDay(parseRange("today to friday").start, Date()))
        }

        @Test("an unrecognised side makes the whole range unrecognised")
        func unrecognisedSide() {
            #expect(throws: RangeParseError.unrecognised("march 15 to banana")) {
                try parseRange("march 15 to banana")
            }
        }
    }

    @Suite("explicit ranges — the start takes its year from the end")
    struct ExplicitRangeYears {
        @Test("a range that began yesterday starts this year, not next")
        func startStaysInEndsYear() throws {
            #expect(try parseRange("november 2 to november 4", now: nov3()).start == day(2026, 11, 2))
        }

        @Test("a range that began yesterday ends this year")
        func endStaysThisYear() throws {
            #expect(try sameDay(parseRange("november 2 to november 4", now: nov3()).end, day(2026, 11, 4)))
        }

        @Test("a range entirely past this year rolls both ends to next year")
        func bothEndsRoll() throws {
            #expect(try parseRange("march 15 to march 20", now: nov3()).start == day(2027, 3, 15))
        }

        @Test("a range across the new year starts in December of this year")
        func newYearStart() throws {
            #expect(try parseRange("december 20 to january 5", now: nov3()).start == day(2026, 12, 20))
        }

        @Test("a range across the new year ends in January of next year")
        func newYearEnd() throws {
            #expect(try sameDay(parseRange("december 20 to january 5", now: nov3()).end, day(2027, 1, 5)))
        }

        @Test("abbreviated month names work in a range")
        func abbreviatedRange() throws {
            #expect(try parseRange("nov 2 to nov 3", now: nov3()).start == day(2026, 11, 2))
        }

        @Test("a start with its own year keeps it")
        func startWithYear() throws {
            #expect(try parseRange("november 2 2025 to november 4", now: nov3()).start == day(2025, 11, 2))
        }

        @Test("a range that ends before it starts is an error")
        func endsBeforeStart() throws {
            #expect(throws: RangeParseError.endsBeforeStart("2026-11-05 to 2026-11-02")) {
                try parseRange("2026-11-05 to 2026-11-02", now: nov3())
            }
        }
    }

    @Suite("explicit ranges — a weekday start is the latest one on or before the end")
    struct ExplicitRangeWeekdays {
        /// Wednesday, November 4, 2026 at noon.
        func nov4() throws -> Date {
            try day(2026, 11, 4, hour: 12)
        }

        @Test("'monday to friday' said on a Wednesday starts two days ago")
        func mondayToFridayStart() throws {
            #expect(try parseRange("monday to friday", now: nov4()).start == day(2026, 11, 2))
        }

        @Test("'monday to friday' said on a Wednesday ends two days from now")
        func mondayToFridayEnd() throws {
            #expect(try sameDay(parseRange("monday to friday", now: nov4()).end, day(2026, 11, 6)))
        }

        @Test("a weekday start that is also the end's weekday starts on the end's day")
        func sameWeekday() throws {
            #expect(try parseRange("friday to november 6", now: nov4()).start == day(2026, 11, 6))
        }

        @Test("'friday to monday' said on a Wednesday starts this Friday")
        func fridayToMonday() throws {
            #expect(try parseRange("friday to monday", now: nov4()).start == day(2026, 11, 6))
        }
    }

    @Suite("range boundary times")
    struct RangeBoundaryTimes {
        @Test("single-day range starts at midnight")
        func startsAtMidnight() throws {
            let comps = try cal.dateComponents([.hour, .minute, .second], from: parseRange("today").start)
            #expect(comps.hour == 0 && comps.minute == 0 && comps.second == 0)
        }

        @Test("single-day range ends at 23:59:59")
        func endsAtEndOfDay() throws {
            let comps = try cal.dateComponents([.hour, .minute, .second], from: parseRange("today").end)
            #expect(comps.hour == 23 && comps.minute == 59 && comps.second == 59)
        }
    }

    @Suite("invalid input")
    struct InvalidInput {
        @Test("unrecognized input is an error naming the input")
        func unrecognized() {
            #expect(throws: RangeParseError.unrecognised("banana")) { try parseRange("banana") }
        }

        @Test("an empty string is an error")
        func empty() {
            #expect(throws: RangeParseError.unrecognised("")) { try parseRange("") }
        }
    }
}

@Suite("parseRange(trailingArgs:default:)")
struct ParseRangeTrailingArgsTests {
    @Test("uses the default when no range follows the command")
    func usesDefault() throws {
        #expect(try parseRange(trailingArgs: ["what"], default: "today").isSingleDay)
    }

    @Test("joins the words after the command into one range")
    func joinsTrailingWords() throws {
        #expect(try !parseRange(trailingArgs: ["what", "next", "week"], default: "today").isSingleDay)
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

@Suite("parseSingleDate")
struct ParseSingleDateTests {
    @Test("'today' resolves to now")
    func todayResolves() throws {
        #expect(try parseSingleDate("today", cal: cal, now: nov3()) == nov3())
    }

    @Test("'tomorrow' resolves to tomorrow")
    func tomorrowResolves() throws {
        #expect(try sameDay(#require(parseSingleDate("tomorrow", cal: cal, now: nov3())), day(2026, 11, 4)))
    }

    @Test("'friday' resolves to the coming Friday")
    func fridayResolves() throws {
        #expect(try sameDay(#require(parseSingleDate("friday", cal: cal, now: nov3())), day(2026, 11, 6)))
    }

    @Test("a month and day resolves to its next occurrence")
    func monthDayResolves() throws {
        #expect(try parseSingleDate("march 15", cal: cal, now: nov3()) == day(2027, 3, 15))
    }

    @Test("an ISO date resolves to exactly that date")
    func isoResolves() throws {
        #expect(try parseSingleDate("2026-03-15", cal: cal, now: nov3()) == day(2026, 3, 15))
    }

    @Test("returns nil for unrecognized input")
    func nilForUnrecognized() throws {
        #expect(try parseSingleDate("banana", cal: cal, now: nov3()) == nil)
    }

    @Test("returns nil for two words that aren't a month and day")
    func nilForTwoWords() throws {
        #expect(try parseSingleDate("banana 5", cal: cal, now: nov3()) == nil)
    }

    @Test("returns nil for an ISO-shaped date with a non-number part")
    func nilForBadIso() throws {
        #expect(try parseSingleDate("2026-x-15", cal: cal, now: nov3()) == nil)
    }

    @Test("returns nil for three words that aren't a date")
    func nilForThreeWords() throws {
        #expect(try parseSingleDate("not a date", cal: cal, now: nov3()) == nil)
    }

    @Test("returns nil for a numeric date with too many parts")
    func nilForFourNumbers() throws {
        #expect(try parseSingleDate("1/2/3/4", cal: cal, now: nov3()) == nil)
    }

    @Test("returns nil for a numeric date with a non-number part")
    func nilForNonNumber() throws {
        #expect(try parseSingleDate("3/x", cal: cal, now: nov3()) == nil)
    }
}

@Suite("formatRangeDescription")
struct FormatRangeDescriptionTests {
    @Test("single-day description includes a weekday name")
    func singleDayIncludesWeekday() throws {
        let desc = try formatRangeDescription(parseRange("today"))
        let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        #expect(names.contains(where: { desc.contains($0) }))
    }

    @Test("multi-day description includes an en-dash")
    func multiDayIncludesEnDash() throws {
        let desc = try formatRangeDescription(parseRange("week"))
        #expect(desc.contains("–"))
    }

    @Test("a range across years shows both years")
    func acrossYearsShowsYears() throws {
        let desc = try formatRangeDescription(parseRange("december 20 to january 5", now: nov3()))
        #expect(desc == "Dec 20, 2026 – Jan 5, 2027")
    }
}
