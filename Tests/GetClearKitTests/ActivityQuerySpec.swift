// ActivityQuerySpec.swift
//
// Tests for GetClearKit ActivityQuery — the one way `what` and `recap` resolve their range
// and read the activity log.

import Foundation
import GetClearKit
import Testing

/// A temp log directory holding one entry per (time, tool), written as ActivityLog writes them.
private func logDirectory(_ entries: [(Date, String)]) -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("gc-query-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    for (date, tool) in entries {
        let file = dir.appendingPathComponent("\(ISO8601DateFormatter.logFileDateString(date)).log")
        let line =
            #"{"ts":"\#(ISO8601DateFormatter().string(from: date))","tool":"\#(tool)","cmd":"add","desc":"Entry","container":null}"# +
            "\n"
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? line.write(to: file, atomically: true, encoding: .utf8)
        }
    }
    return dir
}

/// Saturday, November 28, 2026 at 4pm.
private let afternoon = pinnedClock(2026, 11, 28, 16)

@Suite("ActivityQuery.resolve")
struct ActivityQueryTests {
    @Suite("the default range, outside the night-owl window")
    struct DefaultRange {
        @Test("shows today's entries")
        func todaysEntries() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 28, 10).now, "reminders")])
            #expect(try ActivityQuery.resolve(rangeText: nil, tool: nil, clock: afternoon, baseDirectory: dir).entries.count == 1)
        }

        @Test("knows the day shown is today")
        func isCalendarToday() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 28, 10).now, "reminders")])
            #expect(try ActivityQuery.resolve(rangeText: nil, tool: nil, clock: afternoon, baseDirectory: dir).isCalendarToday)
        }

        @Test("filters to the tool asked for")
        func toolFilter() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 28, 10).now, "reminders"),
                                    (pinnedClock(2026, 11, 28, 11).now, "calendar")])
            #expect(try ActivityQuery.resolve(rangeText: nil, tool: "calendar", clock: afternoon, baseDirectory: dir).entries.count == 1)
        }
    }

    @Suite("arguments as typed")
    struct TrailingArgs {
        @Test("with nothing after the command word, the range is today")
        func noRange() throws {
            #expect(try ActivityQuery.resolve(trailingArgs: ["what"], tool: nil, clock: afternoon, baseDirectory: logDirectory([]))
                .range.isSingleDay)
        }

        @Test("the words after the command word are joined into one range")
        func joined() throws {
            #expect(try ActivityQuery.resolve(trailingArgs: ["what", "last", "week"], tool: nil, clock: afternoon,
                                              baseDirectory: logDirectory([])).range.name == .span("last week"))
        }
    }

    @Suite("an explicit range")
    struct ExplicitRange {
        @Test("reads every day in the range")
        func everyDay() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 20, 10).now, "mail"),
                                    (pinnedClock(2026, 11, 25, 10).now, "mail")])
            let result = try ActivityQuery.resolve(rangeText: "nov 20 to nov 28", tool: nil, clock: afternoon, baseDirectory: dir)
            #expect(result.entries.count == 2)
        }

        @Test("a single past day is shown as that day")
        func singlePastDay() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 27, 10).now, "mail")])
            let result = try ActivityQuery.resolve(rangeText: "yesterday", tool: nil, clock: afternoon, baseDirectory: dir)
            #expect(result.dayShown == midnight(2026, 11, 27))
        }

        @Test("a range that isn't a range is an error")
        func badRange() {
            #expect(throws: RangeParseError.unrecognised("banana")) {
                try ActivityQuery.resolve(rangeText: "banana", tool: nil, clock: afternoon)
            }
        }
    }

    @Suite("the span shown")
    struct Span {
        @Test("is the range itself when nothing was substituted")
        func range() throws {
            let result = try ActivityQuery.resolve(rangeText: "yesterday", tool: nil, clock: afternoon, baseDirectory: logDirectory([]))
            #expect(result.span(calendar: afternoon.calendar).lowerBound == midnight(2026, 11, 27))
        }

        @Test("is the whole substituted day when the fallback chose a recent session")
        func substituted() {
            let today = try? parseRange("today", clock: afternoon, outlook: .back)
            let result = today.map {
                ActivityResult(range: $0, entries: [], dayShown: midnight(2026, 11, 27), clock: afternoon)
            }
            #expect(result?.span(calendar: afternoon.calendar).lowerBound == midnight(2026, 11, 27))
        }
    }

    @Suite("inside the night-owl window")
    struct NightOwl {
        /// Saturday, Nov 28, 2026 at 1am: the day you're in is still Friday.
        let oneAM = pinnedClock(2026, 11, 28, 1)

        @Test("the default range shows the day you're in")
        func dayYoureIn() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 27, 22).now, "reminders")])
            #expect(try ActivityQuery.resolve(rangeText: nil, tool: nil, clock: oneAM, baseDirectory: dir).dayShown == midnight(
                2026,
                11,
                27
            ))
        }

        @Test("activity after midnight still counts as the day you're in")
        func afterMidnight() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 27, 22).now, "reminders"),
                                    (pinnedClock(2026, 11, 28, 0, 30).now, "reminders")])
            #expect(try ActivityQuery.resolve(rangeText: nil, tool: nil, clock: oneAM, baseDirectory: dir).entries.count == 2)
        }

        @Test("the day shown is not the calendar day")
        func notCalendarToday() throws {
            let dir = logDirectory([(pinnedClock(2026, 11, 27, 22).now, "reminders")])
            #expect(try !ActivityQuery.resolve(rangeText: nil, tool: nil, clock: oneAM, baseDirectory: dir).isCalendarToday)
        }
    }
}
