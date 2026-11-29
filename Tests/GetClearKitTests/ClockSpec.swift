// ClockSpec.swift
//
// Tests for GetClearKit Clock — one reading of now, and the 2am night-owl window.

import Foundation
import GetClearKit
import Testing

@Suite("Clock")
struct ClockTests {
    @Suite("the night-owl window")
    struct NightOwlWindow {
        @Test("midnight is inside the window")
        func midnightInside() {
            #expect(pinnedClock(2026, 11, 28, 0, 0).isInNightOwlWindow)
        }

        @Test("1:59am is inside the window")
        func justBeforeTwoInside() {
            #expect(pinnedClock(2026, 11, 28, 1, 59).isInNightOwlWindow)
        }

        @Test("2:00am is outside the window")
        func twoOutside() {
            #expect(!pinnedClock(2026, 11, 28, 2, 0).isInNightOwlWindow)
        }

        @Test("the last minute of the day is outside the window")
        func lateEveningOutside() {
            #expect(!pinnedClock(2026, 11, 28, 23, 59).isInNightOwlWindow)
        }

        @Test("on the night 2am is skipped, 3am is outside the window")
        func springForward() {
            #expect(!pinnedClock(2027, 3, 14, 3, 0).isInNightOwlWindow)
        }

        @Test("on the night 1am repeats, the second 1:30am is still inside the window")
        func fallBack() {
            let first = pinnedClock(2027, 11, 7, 1, 30)
            let second = Clock(now: first.now.addingTimeInterval(3600), calendar: first.calendar)
            #expect(second.isInNightOwlWindow)
        }
    }

    @Suite("the two todays")
    struct TwoTodays {
        @Test("the calendar day starts at midnight")
        func calendarToday() {
            #expect(pinnedClock(2026, 11, 28, 16).calendarToday == midnight(2026, 11, 28))
        }

        @Test("inside the window, the day you're in is the previous day")
        func dayYoureInInsideWindow() {
            #expect(pinnedClock(2026, 11, 28, 1).dayYoureIn == midnight(2026, 11, 27))
        }

        @Test("outside the window, the day you're in is the calendar day")
        func dayYoureInOutsideWindow() {
            #expect(pinnedClock(2026, 11, 28, 16).dayYoureIn == midnight(2026, 11, 28))
        }

        @Test("just after midnight on the 1st, the day you're in is the last day of the previous month")
        func acrossMonth() {
            #expect(pinnedClock(2026, 12, 1, 1).dayYoureIn == midnight(2026, 11, 30))
        }

        @Test("just after midnight on New Year's Day, the day you're in is New Year's Eve")
        func acrossYear() {
            #expect(pinnedClock(2027, 1, 1, 1).dayYoureIn == midnight(2026, 12, 31))
        }

        @Test("looking back inside the window, today is the day you're in")
        func todayLookingBack() {
            #expect(pinnedClock(2026, 11, 28, 1).today(for: .back) == midnight(2026, 11, 27))
        }

        @Test("looking ahead inside the window, today is the calendar day")
        func todayLookingAhead() {
            #expect(pinnedClock(2026, 11, 28, 1).today(for: .ahead) == midnight(2026, 11, 28))
        }
    }

    @Test("the window ends at 2am")
    func boundary() {
        #expect(Clock.nightOwlEndHour == 2)
    }
}
