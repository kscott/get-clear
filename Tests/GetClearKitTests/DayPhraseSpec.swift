// DayPhraseSpec.swift
//
// Tests for GetClearKit DayPhrase — reading a day phrase and resolving it against a Clock.
// Fixtures: contracts/day-resolution.md (spec 019).

import Foundation
@testable import GetClearKit
import Testing

private let cal = testCalendar()

/// Saturday, November 28, 2026 at 4pm, outside the night-owl window.
private let afternoon = pinnedClock(2026, 11, 28, 16)

@Suite("parseDayPhrase")
struct ParseDayPhraseTests {
    @Suite("relative days stay relative")
    struct RelativeDays {
        @Test("'today' is today, counted at resolve time")
        func today() {
            #expect(parseDayPhrase("today", cal: cal) == .relative(0))
        }

        @Test("'tomorrow' is one day on")
        func tomorrow() {
            #expect(parseDayPhrase("tomorrow", cal: cal) == .relative(1))
        }

        @Test("'yesterday' is one day back")
        func yesterday() {
            #expect(parseDayPhrase("yesterday", cal: cal) == .relative(-1))
        }
    }

    @Suite("weekdays")
    struct Weekdays {
        @Test("a weekday name is a weekday still needing a week")
        func weekday() {
            #expect(parseDayPhrase("friday", cal: cal) == .weekday(6))
        }

        @Test("'next' before a weekday adds nothing")
        func next() {
            #expect(parseDayPhrase("next friday", cal: cal) == .weekday(6))
        }

        @Test("'this' before a weekday adds nothing")
        func this() {
            #expect(parseDayPhrase("this friday", cal: cal) == .weekday(6))
        }
    }

    @Suite("dates")
    struct Dates {
        @Test("a month and day still needs a year")
        func monthDay() {
            #expect(parseDayPhrase("march 15", cal: cal) == .yearless(month: 3, day: 15))
        }

        @Test("an abbreviated month is understood")
        func abbreviated() {
            #expect(parseDayPhrase("mar 15", cal: cal) == .yearless(month: 3, day: 15))
        }

        @Test("a short numeric date still needs a year")
        func shortNumeric() {
            #expect(parseDayPhrase("3/15", cal: cal) == .yearless(month: 3, day: 15))
        }

        @Test("a month, day, and year is fixed")
        func monthDayYear() {
            #expect(parseDayPhrase("march 10, 2027", cal: cal) == .fixed(midnight(2027, 3, 10)))
        }

        @Test("the day may come before the month")
        func dayFirst() {
            #expect(parseDayPhrase("10 march 2027", cal: cal) == .fixed(midnight(2027, 3, 10)))
        }

        @Test("a two-digit year is in the 2000s")
        func twoDigitYear() {
            #expect(parseDayPhrase("mar 10 27", cal: cal) == .fixed(midnight(2027, 3, 10)))
        }

        @Test("an ISO date is fixed")
        func iso() {
            #expect(parseDayPhrase("2027-03-10", cal: cal) == .fixed(midnight(2027, 3, 10)))
        }

        @Test("a US date reads month first")
        func usDate() {
            #expect(parseDayPhrase("3/10/27", cal: cal) == .fixed(midnight(2027, 3, 10)))
        }
    }

    @Suite("filler and bad input")
    struct FillerAndBadInput {
        @Test("a leading 'on' is ignored")
        func leadingOn() {
            #expect(parseDayPhrase("on friday", cal: cal) == .weekday(6))
        }

        @Test("an unknown word is not a day")
        func unknownWord() {
            #expect(parseDayPhrase("banana", cal: cal) == nil)
        }

        @Test("two words that aren't a month and day are not a day")
        func twoWords() {
            #expect(parseDayPhrase("banana 5", cal: cal) == nil)
        }

        @Test("three words that aren't a date are not a day")
        func threeWords() {
            #expect(parseDayPhrase("not a date", cal: cal) == nil)
        }

        @Test("three words ending in a year, with no month among them, are not a day")
        func yearButNoMonth() {
            #expect(parseDayPhrase("10 11 2027", cal: cal) == nil)
        }

        @Test("three words with a non-number year are not a day")
        func badYear() {
            #expect(parseDayPhrase("march 10 soon", cal: cal) == nil)
        }

        @Test("four words are not a day")
        func fourWords() {
            #expect(parseDayPhrase("one two three four", cal: cal) == nil)
        }

        @Test("a numeric date with a non-number part is not a day")
        func badShortNumeric() {
            #expect(parseDayPhrase("3/x", cal: cal) == nil)
        }

        @Test("a full numeric date with a non-number part is not a day")
        func badFullNumeric() {
            #expect(parseDayPhrase("2026-x-15", cal: cal) == nil)
        }

        @Test("a lone number is not a day")
        func loneNumber() {
            #expect(parseDayPhrase("15", cal: cal) == nil)
        }

        @Test("a numeric date with too many parts is not a day")
        func tooManyParts() {
            #expect(parseDayPhrase("1/2/3/4", cal: cal) == nil)
        }
    }
}

@Suite("resolveDay — outside the night-owl window")
struct ResolveDayTests {
    @Suite("relative days")
    struct Relative {
        @Test("'today' looking ahead is today")
        func todayAhead() {
            #expect(resolveDay("today", clock: afternoon, outlook: .ahead) == ResolvedDay(
                date: midnight(2026, 11, 28),
                isSurprising: false
            ))
        }

        @Test("'today' looking back is also today outside the window")
        func todayBack() {
            #expect(resolveDay("today", clock: afternoon, outlook: .back) == ResolvedDay(date: midnight(2026, 11, 28), isSurprising: false))
        }

        @Test("'tomorrow' is the next calendar day")
        func tomorrow() {
            #expect(resolveDay("tomorrow", clock: afternoon, outlook: .ahead) == ResolvedDay(
                date: midnight(2026, 11, 29),
                isSurprising: false
            ))
        }

        @Test("'yesterday' is the previous calendar day")
        func yesterday() {
            #expect(resolveDay("yesterday", clock: afternoon, outlook: .back) == ResolvedDay(
                date: midnight(2026, 11, 27),
                isSurprising: false
            ))
        }
    }

    @Suite("weekdays")
    struct Weekdays {
        @Test("a weekday later this week is this week's, and unsurprising")
        func laterThisWeek() {
            #expect(resolveDay("friday", clock: afternoon, outlook: .ahead) == ResolvedDay(
                date: midnight(2026, 12, 4),
                isSurprising: false
            ))
        }

        @Test("today's weekday is next week's, which is surprising")
        func todaysWeekday() {
            #expect(resolveDay("saturday", clock: afternoon, outlook: .ahead) == ResolvedDay(
                date: midnight(2026, 12, 5),
                isSurprising: true
            ))
        }
    }

    @Suite("dates")
    struct Dates {
        @Test("a yearless date that is today means today")
        func yearlessToday() {
            #expect(resolveDay("nov 28", clock: afternoon, outlook: .ahead)?.date == midnight(2026, 11, 28))
        }

        @Test("a yearless date already past this year is next year's")
        func yearlessPast() {
            #expect(resolveDay("nov 20", clock: afternoon, outlook: .ahead)?.date == midnight(2027, 11, 20))
        }

        @Test("a yearless date later this year is this year's")
        func yearlessLater() {
            #expect(resolveDay("dec 4", clock: afternoon, outlook: .ahead)?.date == midnight(2026, 12, 4))
        }

        @Test("a typed date is surprising, so output shows the date itself")
        func typedDateSurprising() {
            #expect(resolveDay("dec 4", clock: afternoon, outlook: .ahead)?.isSurprising == true)
        }

        @Test("a date with a year is exactly that date, even in the past")
        func fixedPast() {
            #expect(resolveDay("2026-11-01", clock: afternoon, outlook: .ahead)?.date == midnight(2026, 11, 1))
        }
    }

    @Test("no day at all means today, unsurprisingly")
    func noDayMeansToday() {
        #expect(resolveDay(orToday: " ", clock: afternoon, outlook: .ahead) == ResolvedDay(
            date: midnight(2026, 11, 28),
            isSurprising: false
        ))
    }

    @Test("a phrase that isn't a day resolves to nothing")
    func notADay() {
        #expect(resolveDay("banana", clock: afternoon, outlook: .ahead) == nil)
    }
}

@Suite("resolveDay — inside the night-owl window (Sat, Nov 28, 2026, 1am)")
struct ResolveDayNightOwlTests {
    /// The day you're in is still Friday, Nov 27.
    private static let oneAM = pinnedClock(2026, 11, 28, 1)
    /// The window has just ended.
    private static let twoAM = pinnedClock(2026, 11, 28, 2)

    private func day(_ s: String, _ outlook: Outlook = .ahead, at clock: Clock = oneAM) -> ResolvedDay? {
        resolveDay(s, clock: clock, outlook: outlook)
    }

    @Test("'today' looking ahead is the calendar day")
    func todayAhead() {
        #expect(day("today") == ResolvedDay(date: midnight(2026, 11, 28), isSurprising: false))
    }

    @Test("'today' looking back is the day you're in, which is surprising")
    func todayBack() {
        #expect(day("today", .back) == ResolvedDay(date: midnight(2026, 11, 27), isSurprising: true))
    }

    @Test("'tomorrow' is the day just begun, which is surprising")
    func tomorrow() {
        #expect(day("tomorrow") == ResolvedDay(date: midnight(2026, 11, 28), isSurprising: true))
    }

    @Test("'yesterday' looks back from the day you're in")
    func yesterday() {
        #expect(day("yesterday", .back)?.date == midnight(2026, 11, 26))
    }

    @Test("today's weekday is the day just begun, not next week")
    func saturday() {
        #expect(day("saturday")?.date == midnight(2026, 11, 28))
    }

    @Test("today's date is the day just begun, not next year")
    func todaysDate() {
        #expect(day("nov 28")?.date == midnight(2026, 11, 28))
    }

    @Test("the day you're in by date is still this year")
    func dayYoureInDate() {
        #expect(day("nov 27")?.date == midnight(2026, 11, 27))
    }

    @Test("a date with a year is unaffected")
    func fixed() {
        #expect(day("2026-11-28")?.date == midnight(2026, 11, 28))
    }

    @Test("at 2:00am the window is over: 'tomorrow' is Sunday")
    func twoAMTomorrow() {
        #expect(day("tomorrow", at: Self.twoAM)?.date == midnight(2026, 11, 29))
    }

    @Test("at 2:00am the window is over: today's weekday is next week")
    func twoAMSaturday() {
        #expect(day("saturday", at: Self.twoAM)?.date == midnight(2026, 12, 5))
    }
}

@Suite("DayReference.latestOccurrence — the latest one on or before the end")
struct LatestOccurrenceTests {
    @Test("a fixed date is itself")
    func fixed() {
        #expect(DayReference.fixed(midnight(2030, 1, 1)).latestOccurrence(
            onOrBefore: midnight(2026, 11, 6),
            clock: afternoon,
            outlook: .ahead
        ) == midnight(2030, 1, 1))
    }

    @Test("a relative day is the day it resolves to")
    func relative() {
        #expect(DayReference.relative(0).latestOccurrence(onOrBefore: midnight(2026, 12, 6), clock: afternoon, outlook: .ahead) == midnight(
            2026,
            11,
            28
        ))
    }

    @Test("a date earlier in the end's year is that year's")
    func sameYear() {
        #expect(DayReference.yearless(month: 11, day: 2).latestOccurrence(
            onOrBefore: midnight(2026, 11, 6),
            clock: afternoon,
            outlook: .ahead
        ) == midnight(2026, 11, 2))
    }

    @Test("a date later in the end's year is the year before's")
    func yearBefore() {
        #expect(DayReference.yearless(month: 12, day: 20).latestOccurrence(
            onOrBefore: midnight(2027, 1, 5),
            clock: afternoon,
            outlook: .ahead
        ) == midnight(2026, 12, 20))
    }

    @Test("a weekday earlier in the end's week is that week's")
    func sameWeek() {
        #expect(DayReference.weekday(2).latestOccurrence(onOrBefore: midnight(2026, 11, 6), clock: afternoon, outlook: .ahead) == midnight(
            2026,
            11,
            2
        ))
    }

    @Test("the end's own weekday is the end's day")
    func endsWeekday() {
        #expect(DayReference.weekday(6).latestOccurrence(onOrBefore: midnight(2026, 11, 6), clock: afternoon, outlook: .ahead) == midnight(
            2026,
            11,
            6
        ))
    }
}

@Suite("WeekdayNames")
struct WeekdayNamesTests {
    @Test("a name's number matches Calendar's, Sunday first")
    func number() {
        #expect(WeekdayNames.all.compactMap(WeekdayNames.number) == Array(1 ... 7))
    }

    @Test("a number names its weekday")
    func name() {
        #expect(WeekdayNames.name(2) == "monday")
    }

    @Test("a number outside 1–7 names nothing")
    func outOfRange() {
        #expect(WeekdayNames.name(8) == nil)
    }

    @Test("text that isn't a weekday name has no number")
    func notAWeekday() {
        #expect(WeekdayNames.number("mon") == nil)
    }
}
