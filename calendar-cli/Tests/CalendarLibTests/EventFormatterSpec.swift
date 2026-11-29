// EventFormatterSpec.swift
// Tests for CalendarLib EventFormatter — event lines, day headers, and `next` labels.

import CalendarLib
import Foundation
import GetClearKit
import Testing

/// Saturday, November 28, 2026 at 4pm.
private let clock = pinnedClock(2026, 11, 28, 16)
private let display = DateDisplay(clock: clock)

private func at(_ month: Int, _ day: Int, _ hour: Int) -> Date {
    pinnedClock(2026, month, day, hour).now
}

private func timedEvent(
    title: String = "Test Event", month: Int = 11, day: Int = 28, startHour: Int = 14, endHour: Int = 15,
    location: String? = nil
) -> EventItem {
    EventItem(identifier: "test-id", title: title, startDate: at(month, day, startHour),
              endDate: at(month, day, endHour), isAllDay: false, calendarTitle: "Work", location: location)
}

private func allDayEvent(title: String = "Holiday") -> EventItem {
    let start = clock.calendarToday
    let end = clock.calendar.date(byAdding: DateComponents(day: 1, second: -1), to: start)
    return EventItem(identifier: "all-day-id", title: title, startDate: start, endDate: end,
                     isAllDay: true, calendarTitle: "Home")
}

// MARK: - eventLine

@Suite("eventLine")
struct EventLineTests {
    @Suite("timed events")
    struct TimedEvents {
        @Test("contains the event title")
        func containsTitle() {
            #expect(eventLine(for: timedEvent(title: "Team Sync"), display: display).contains("Team Sync"))
        }

        @Test("shows the start and end times in the display's time form")
        func times() {
            #expect(eventLine(for: timedEvent(), display: display).contains("2:00\u{202F}PM – 3:00\u{202F}PM"))
        }

        @Test("does not contain 'All day'")
        func noAllDay() {
            #expect(!eventLine(for: timedEvent(), display: display).contains("All day"))
        }
    }

    @Suite("all-day events")
    struct AllDayEvents {
        @Test("contains 'All day'")
        func containsAllDay() {
            #expect(eventLine(for: allDayEvent(), display: display).contains("All day"))
        }

        @Test("does not contain a time")
        func noTime() {
            #expect(!eventLine(for: allDayEvent(), display: display).contains("AM"))
        }
    }

    @Suite("location")
    struct Location {
        @Test("appends location after ' · ' separator")
        func appendsAfterSeparator() {
            #expect(eventLine(for: timedEvent(location: "Zoom"), display: display).contains(" · Zoom"))
        }

        @Test("uses only the first line of a multi-line location")
        func usesFirstLineOnly() {
            #expect(!eventLine(for: timedEvent(location: "123 Main St\nFloor 2"), display: display).contains("Floor 2"))
        }

        @Test("truncates location longer than 50 characters")
        func truncatesLongLocation() {
            let long = String(repeating: "A", count: 60)
            #expect(eventLine(for: timedEvent(location: long), display: display).contains(String(repeating: "A", count: 50) + "…"))
        }

        @Test("does not truncate a location of exactly 50 characters")
        func noTruncateExactly50() {
            #expect(!eventLine(for: timedEvent(location: String(repeating: "B", count: 50)), display: display).contains("…"))
        }

        @Test("omits ' · ' when location is empty")
        func omitsSeparatorWhenEmpty() {
            #expect(!eventLine(for: timedEvent(location: ""), display: display).contains(" · "))
        }
    }
}

// MARK: - formatGrouped

@Suite("formatGrouped")
struct FormatGroupedTests {
    @Test("heads each day the way a person would say it")
    func headers() {
        let events = [timedEvent(day: 28), timedEvent(month: 11, day: 29), timedEvent(month: 12, day: 2), timedEvent(month: 12, day: 5)]
        let out = formatGrouped(events, display: display)
        #expect(["Today", "Tomorrow", "Wednesday", "Sat, Dec 5"].allSatisfy { out.contains("\($0)\n") })
    }
}

// MARK: - nextRelativeLabel

@Suite("nextRelativeLabel")
struct NextRelativeLabelTests {
    @Test("today is 'Today'")
    func today() {
        #expect(nextRelativeLabel(for: at(11, 28, 18), display: display) == "Today")
    }

    @Test("tomorrow is 'Tomorrow'")
    func tomorrow() {
        #expect(nextRelativeLabel(for: at(11, 29, 10), display: display) == "Tomorrow")
    }

    @Test("a day this week is its weekday name")
    func thisWeek() {
        #expect(nextRelativeLabel(for: at(12, 2, 9), display: display) == "Wednesday")
    }

    @Test("a day a week or more out is its date")
    func weekOut() {
        #expect(nextRelativeLabel(for: at(12, 5, 9), display: display) == "Sat, Dec 5")
    }
}
