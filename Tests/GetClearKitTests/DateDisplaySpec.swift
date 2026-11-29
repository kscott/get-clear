// DateDisplaySpec.swift
//
// Tests for GetClearKit DateDisplay — the one way the suite shows a date or time.
// Fixtures: contracts/date-display.md § DateDisplay primitives (spec 019).

import Foundation
import GetClearKit
import Testing

/// Saturday, November 28, 2026 at 4pm, en_US, 12-hour.
private let display = DateDisplay(clock: pinnedClock(2026, 11, 28, 16))

private func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    pinnedClock(year, month, day, hour, minute).now
}

@Suite("DateDisplay")
struct DateDisplayTests {
    @Suite("a day, in friendly words when nothing could surprise")
    struct Day {
        @Test("today is 'today'")
        func today() {
            #expect(display.day(midnight(2026, 11, 28)) == "today")
        }

        @Test("tomorrow is 'tomorrow'")
        func tomorrow() {
            #expect(display.day(midnight(2026, 11, 29)) == "tomorrow")
        }

        @Test("yesterday is 'yesterday'")
        func yesterday() {
            #expect(display.day(midnight(2026, 11, 27)) == "yesterday")
        }

        @Test("a day two to six days ahead is its weekday name")
        func weekdayName() {
            #expect(display.day(midnight(2026, 12, 4)) == "Friday")
        }

        @Test("a day a week out is its specific date")
        func weekOut() {
            #expect(display.day(midnight(2026, 12, 5)) == "Sat, Dec 5")
        }

        @Test("a past day before yesterday is its specific date")
        func earlierPast() {
            #expect(display.day(midnight(2026, 11, 25)) == "Wed, Nov 25")
        }

        @Test("a day in another year carries the year")
        func otherYear() {
            #expect(display.day(midnight(2027, 3, 15)) == "Mon, Mar 15, 2027")
        }

        @Test("asking for the specific date overrides the friendly word")
        func specific() {
            #expect(display.day(midnight(2026, 12, 4), specific: true) == "Fri, Dec 4")
        }
    }

    @Suite("a day and time")
    struct DayAndTime {
        @Test("a time follows the day with 'at', with the system's narrow no-break space before PM")
        func withTime() {
            #expect(display.dayAndTime(at(2026, 12, 4, 15), hasTime: true) == "Friday at 3:00\u{202F}PM")
        }

        @Test("without a time, it's just the day")
        func withoutTime() {
            #expect(display.dayAndTime(at(2026, 12, 4, 9), hasTime: false) == "Friday")
        }

        @Test("a Mac set to 24-hour time shows a 24-hour time")
        func twentyFourHour() {
            let cal = testCalendar(locale: "en_US@hours=h23")
            let display24 = DateDisplay(clock: pinnedClock(2026, 11, 28, 16, calendar: cal))
            #expect(display24.dayAndTime(at(2026, 12, 4, 15), hasTime: true) == "Friday at 15:00")
        }
    }

    @Suite("a header")
    struct Header {
        @Test("today's header is capitalized")
        func today() {
            #expect(display.header(midnight(2026, 11, 28)) == "Today")
        }

        @Test("a weekday header is its name")
        func weekday() {
            #expect(display.header(midnight(2026, 12, 1)) == "Tuesday")
        }
    }

    @Suite("a range")
    struct Range {
        private func range(_ start: Date, _ end: Date, name: RangeName? = nil, single: Bool = false) -> ParsedRange {
            ParsedRange(start: start, end: end, isSingleDay: single, name: name)
        }

        @Test("specific dates in this year carry no year")
        func thisYear() {
            #expect(display.range(range(midnight(2026, 11, 20), midnight(2026, 11, 28))) == "Nov 20 – Nov 28")
        }

        @Test("specific dates in another year carry the year once, after the end")
        func otherYear() {
            #expect(display.range(range(midnight(2027, 11, 20), midnight(2027, 11, 28))) == "Nov 20 – Nov 28, 2027")
        }

        @Test("specific dates across two years carry both years")
        func acrossYears() {
            #expect(display.range(range(midnight(2026, 12, 20), midnight(2027, 1, 5))) == "Dec 20, 2026 – Jan 5, 2027")
        }

        @Test("a named span reads as its name")
        func span() {
            #expect(display.range(range(midnight(2026, 11, 23), midnight(2026, 11, 29), name: .span("this week"))) == "this week")
        }

        @Test("an N-day window reads as 'in the next N days'")
        func days() {
            #expect(display.range(range(midnight(2026, 11, 28), midnight(2026, 12, 27), name: .days(30))) == "in the next 30 days")
        }

        @Test("a named single day reads as the friendly day")
        func namedDay() {
            #expect(display.range(range(midnight(2026, 12, 4), midnight(2026, 12, 4), name: .day, single: true)) == "Friday")
        }

        @Test("an unnamed single day reads as its specific date")
        func unnamedDay() {
            #expect(display.range(range(midnight(2026, 12, 4), midnight(2026, 12, 4), single: true)) == "Fri, Dec 4")
        }
    }

    @Test("one display can format from many threads at once, as parallel tests do")
    func sharedAcrossThreads() {
        let fresh = DateDisplay(clock: pinnedClock(2026, 11, 28, 16))
        let results = UnsafeMutableBufferPointer<Bool>.allocate(capacity: 200)
        defer { results.deallocate() }
        DispatchQueue.concurrentPerform(iterations: 200) { i in
            let date = midnight(2026, 12, 1 + i % 28)
            results[i] = !fresh.day(date, specific: true).isEmpty && !fresh.time(date).isEmpty
        }
        #expect(results.allSatisfy { $0 })
    }
}
