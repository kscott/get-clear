// RecapFormatterSpec.swift
//
// Tests for get-clear RecapFormatter — recap output: empty messages (spec 019 FR-006) and the
// single-day header.

import Foundation
@testable import GetClear
import GetClearKit
import Testing

private func clock(_ hour: Int) -> Clock {
    var cal = Calendar(identifier: .gregorian)
    cal.locale = Locale(identifier: "en_US")
    cal.timeZone = TimeZone(identifier: "America/Denver") ?? .current
    cal.firstWeekday = 2
    let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: hour)) ?? Date()
    return Clock(now: now, calendar: cal)
}

private func activity(_ rangeText: String, at clock: Clock) throws -> ActivityResult {
    let range = try parseRange(rangeText, clock: clock, outlook: .back)
    let day: Date? = range.isSingleDay ? range.start : nil
    let isToday = day.map { clock.calendar.isDate($0, inSameDayAs: clock.calendarToday) } ?? false
    return ActivityResult(range: range, entries: [], dayShown: day, isCalendarToday: isToday)
}

private let empty = RecapResult(groups: [], timespan: nil)
private let sent = RecapResult(
    groups: [.sent([ActivityLogEntry(ts: Date(), tool: "mail", cmd: "send", desc: "Alex Re: notes", container: nil)])],
    timespan: nil
)

@Suite("formatRecap")
struct FormatRecapTests {
    @Suite("nothing recorded")
    struct Empty {
        @Test("an empty today is quiet, ready for the next thing")
        func today() throws {
            let c = clock(16)
            #expect(try formatRecap(empty, activity: activity("today", at: c), display: DateDisplay(clock: c))
                == "Quiet so far. Ready for the next thing.")
        }

        @Test("an empty span keeps its friendly name")
        func span() throws {
            let c = clock(16)
            #expect(try formatRecap(empty, activity: activity("last week", at: c), display: DateDisplay(clock: c))
                == "Nothing recorded last week.")
        }

        @Test("just after midnight, an empty day you're in is named by its date")
        func nightOwl() throws {
            let c = clock(1)
            #expect(try formatRecap(empty, activity: activity("today", at: c), display: DateDisplay(clock: c))
                == "Nothing recorded Fri, Nov 27.")
        }
    }

    @Suite("a single day's header")
    struct Header {
        @Test("today's recap is headed 'Today'")
        func today() throws {
            let c = clock(16)
            #expect(try formatRecap(sent, activity: activity("today", at: c), display: DateDisplay(clock: c))
                .hasPrefix("Today\n"))
        }

        @Test("just after midnight, the day you're in is headed by its date")
        func nightOwl() throws {
            let c = clock(1)
            #expect(try formatRecap(sent, activity: activity("today", at: c), display: DateDisplay(clock: c))
                .hasPrefix("Fri, Nov 27\n"))
        }
    }
}
