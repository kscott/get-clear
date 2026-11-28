// DayPhraseSpec.swift
//
// Tests for GetClearKit DayPhrase — reading a day phrase and resolving it against today.

import Foundation
@testable import GetClearKit
import Testing

private let cal = Calendar.current

private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
    try #require(cal.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
}

/// Tuesday, November 3, 2026 at noon.
private func nov3() throws -> Date {
    try day(2026, 11, 3, hour: 12)
}

@Suite("parseDayPhrase")
struct ParseDayPhraseTests {
    @Suite("relative days are fixed")
    struct RelativeDays {
        @Test("'today' is now")
        func today() throws {
            #expect(try parseDayPhrase("today", cal: cal, now: nov3()) == .fixed(nov3()))
        }

        @Test("'tomorrow' is a day after now")
        func tomorrow() throws {
            #expect(try parseDayPhrase("tomorrow", cal: cal, now: nov3()) == .fixed(day(2026, 11, 4, hour: 12)))
        }

        @Test("'yesterday' is a day before now")
        func yesterday() throws {
            #expect(try parseDayPhrase("yesterday", cal: cal, now: nov3()) == .fixed(day(2026, 11, 2, hour: 12)))
        }
    }

    @Suite("weekdays")
    struct Weekdays {
        @Test("a weekday name is a weekday still needing a week")
        func weekday() throws {
            #expect(try parseDayPhrase("friday", cal: cal, now: nov3()) == .weekday(6))
        }

        @Test("'next' before a weekday adds nothing")
        func next() throws {
            #expect(try parseDayPhrase("next friday", cal: cal, now: nov3()) == .weekday(6))
        }

        @Test("'this' before a weekday adds nothing")
        func this() throws {
            #expect(try parseDayPhrase("this friday", cal: cal, now: nov3()) == .weekday(6))
        }
    }

    @Suite("dates")
    struct Dates {
        @Test("a month and day still needs a year")
        func monthDay() throws {
            #expect(try parseDayPhrase("march 15", cal: cal, now: nov3()) == .yearless(month: 3, day: 15))
        }

        @Test("an abbreviated month is understood")
        func abbreviated() throws {
            #expect(try parseDayPhrase("mar 15", cal: cal, now: nov3()) == .yearless(month: 3, day: 15))
        }

        @Test("a short numeric date still needs a year")
        func shortNumeric() throws {
            #expect(try parseDayPhrase("3/15", cal: cal, now: nov3()) == .yearless(month: 3, day: 15))
        }

        @Test("a month, day, and year is fixed")
        func monthDayYear() throws {
            #expect(try parseDayPhrase("march 10, 2027", cal: cal, now: nov3()) == .fixed(day(2027, 3, 10)))
        }

        @Test("the day may come before the month")
        func dayFirst() throws {
            #expect(try parseDayPhrase("10 march 2027", cal: cal, now: nov3()) == .fixed(day(2027, 3, 10)))
        }

        @Test("a two-digit year is in the 2000s")
        func twoDigitYear() throws {
            #expect(try parseDayPhrase("mar 10 27", cal: cal, now: nov3()) == .fixed(day(2027, 3, 10)))
        }

        @Test("an ISO date is fixed")
        func iso() throws {
            #expect(try parseDayPhrase("2027-03-10", cal: cal, now: nov3()) == .fixed(day(2027, 3, 10)))
        }

        @Test("a US date reads month first")
        func usDate() throws {
            #expect(try parseDayPhrase("3/10/27", cal: cal, now: nov3()) == .fixed(day(2027, 3, 10)))
        }
    }

    @Suite("filler and bad input")
    struct FillerAndBadInput {
        @Test("a leading 'on' is ignored")
        func leadingOn() throws {
            #expect(try parseDayPhrase("on friday", cal: cal, now: nov3()) == .weekday(6))
        }

        @Test("an unknown word is not a day")
        func unknownWord() throws {
            #expect(try parseDayPhrase("banana", cal: cal, now: nov3()) == nil)
        }

        @Test("two words that aren't a month and day are not a day")
        func twoWords() throws {
            #expect(try parseDayPhrase("banana 5", cal: cal, now: nov3()) == nil)
        }

        @Test("three words that aren't a date are not a day")
        func threeWords() throws {
            #expect(try parseDayPhrase("not a date", cal: cal, now: nov3()) == nil)
        }

        @Test("three words with a non-number year are not a day")
        func badYear() throws {
            #expect(try parseDayPhrase("march 10 soon", cal: cal, now: nov3()) == nil)
        }

        @Test("four words are not a day")
        func fourWords() throws {
            #expect(try parseDayPhrase("one two three four", cal: cal, now: nov3()) == nil)
        }

        @Test("a numeric date with a non-number part is not a day")
        func badShortNumeric() throws {
            #expect(try parseDayPhrase("3/x", cal: cal, now: nov3()) == nil)
        }

        @Test("a full numeric date with a non-number part is not a day")
        func badFullNumeric() throws {
            #expect(try parseDayPhrase("2026-x-15", cal: cal, now: nov3()) == nil)
        }

        @Test("a numeric date with too many parts is not a day")
        func tooManyParts() throws {
            #expect(try parseDayPhrase("1/2/3/4", cal: cal, now: nov3()) == nil)
        }
    }
}

@Suite("DayReference")
struct DayReferenceTests {
    @Suite("nextOccurrence — the next one after today, never today")
    struct NextOccurrence {
        @Test("a fixed date is itself")
        func fixed() throws {
            #expect(try DayReference.fixed(day(2020, 1, 1)).nextOccurrence(after: nov3(), cal: cal) == day(2020, 1, 1))
        }

        @Test("a date later this year is this year's")
        func laterThisYear() throws {
            let ref = DayReference.yearless(month: 11, day: 4)
            #expect(try ref.nextOccurrence(after: nov3(), cal: cal) == day(2026, 11, 4))
        }

        @Test("today's date is next year's")
        func todaysDate() throws {
            let ref = DayReference.yearless(month: 11, day: 3)
            #expect(try ref.nextOccurrence(after: nov3(), cal: cal) == day(2027, 11, 3))
        }

        @Test("a weekday later this week is this week's")
        func laterThisWeek() throws {
            #expect(try DayReference.weekday(6).nextOccurrence(after: nov3(), cal: cal) == day(2026, 11, 6))
        }

        @Test("today's weekday is next week's")
        func todaysWeekday() throws {
            #expect(try DayReference.weekday(3).nextOccurrence(after: nov3(), cal: cal) == day(2026, 11, 10))
        }
    }

    @Suite("latestOccurrence — the latest one on or before the end")
    struct LatestOccurrence {
        @Test("a fixed date is itself")
        func fixed() throws {
            let end = try day(2026, 11, 6)
            #expect(try DayReference.fixed(day(2030, 1, 1)).latestOccurrence(onOrBefore: end, cal: cal) == day(2030, 1, 1))
        }

        @Test("a date earlier in the end's year is that year's")
        func sameYear() throws {
            let end = try day(2026, 11, 6)
            #expect(try DayReference.yearless(month: 11, day: 2).latestOccurrence(onOrBefore: end, cal: cal) == day(2026, 11, 2))
        }

        @Test("a date later in the end's year is the year before's")
        func yearBefore() throws {
            let end = try day(2027, 1, 5)
            #expect(try DayReference.yearless(month: 12, day: 20).latestOccurrence(onOrBefore: end, cal: cal) == day(2026, 12, 20))
        }

        @Test("a weekday earlier in the end's week is that week's")
        func sameWeek() throws {
            let end = try day(2026, 11, 6)
            #expect(try DayReference.weekday(2).latestOccurrence(onOrBefore: end, cal: cal) == day(2026, 11, 2))
        }

        @Test("the end's own weekday is the end's day")
        func endsWeekday() throws {
            let end = try day(2026, 11, 6)
            #expect(try DayReference.weekday(6).latestOccurrence(onOrBefore: end, cal: cal) == day(2026, 11, 6))
        }
    }
}
