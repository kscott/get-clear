// ActivityLogFormatterSpec.swift
//
// Tests for GetClearKit ActivityLogFormatter — `what` output: empty messages (spec 019 FR-006)
// and day headers (FR-007).

import Foundation
import GetClearKit
import Testing

/// Saturday, November 28, 2026 at 4pm.
private let afternoon = pinnedClock(2026, 11, 28, 16)
/// Saturday, November 28, 2026 at 1am: the day you're in is still Friday.
private let oneAM = pinnedClock(2026, 11, 28, 1)

private func result(
    _ rangeText: String, at clock: Clock, entries: [ActivityLogEntry] = [], dayShown: Date? = nil
) throws -> ActivityResult {
    let range = try parseRange(rangeText, clock: clock, outlook: .back)
    return ActivityResult(range: range, entries: entries, dayShown: dayShown ?? (range.isSingleDay ? range.start : nil),
                          clock: clock)
}

private func entry(at clock: Clock) -> ActivityLogEntry {
    ActivityLogEntry(ts: clock.now, tool: "reminders", cmd: "add", desc: "Pay rent", container: nil)
}

@Suite("ActivityLogFormatter")
struct ActivityLogFormatterTests {
    @Suite("nothing recorded: what's missing, then when")
    struct Empty {
        @Test("today says so far today")
        func today() throws {
            #expect(try ActivityLogFormatter.suiteWhat(result("today", at: afternoon), display: DateDisplay(clock: afternoon))
                == "Nothing recorded so far today.")
        }

        @Test("just after midnight, the day you're in is named by its date")
        func nightOwl() throws {
            #expect(try ActivityLogFormatter.suiteWhat(result("today", at: oneAM), display: DateDisplay(clock: oneAM))
                == "Nothing recorded Fri, Nov 27.")
        }

        @Test("just after midnight, a range through today ends on the day you're in, though it searched past midnight")
        func nightOwlRange() throws {
            #expect(try ActivityLogFormatter.suiteWhat(result("nov 20 to today", at: oneAM), display: DateDisplay(clock: oneAM))
                == "Nothing recorded Nov 20 – Nov 27.")
        }

        @Test("a typed range is named by its dates, not the words typed")
        func typedRange() throws {
            #expect(try ActivityLogFormatter.suiteWhat(result("nov 20 to nov 28", at: afternoon), display: DateDisplay(clock: afternoon))
                == "Nothing recorded Nov 20 – Nov 28.")
        }

        @Test("a span keeps its friendly name")
        func span() throws {
            #expect(try ActivityLogFormatter.suiteWhat(result("last week", at: afternoon), display: DateDisplay(clock: afternoon))
                == "Nothing recorded last week.")
        }

        @Test("a tool's weekday this week is named by the weekday")
        func toolWeekday() throws {
            #expect(try ActivityLogFormatter.perToolWhat(
                result("friday", at: afternoon),
                tool: "calendar",
                display: DateDisplay(clock: afternoon)
            )
                == "Nothing recorded in calendar Friday.")
        }

        @Test("a tool's weekday that moved to next week is named by its date")
        func toolNextWeek() throws {
            #expect(try ActivityLogFormatter.perToolWhat(
                result("saturday", at: afternoon),
                tool: "calendar",
                display: DateDisplay(clock: afternoon)
            )
                == "Nothing recorded in calendar Sat, Dec 5.")
        }

        @Test("a tool's today keeps its wording")
        func toolToday() throws {
            #expect(try ActivityLogFormatter.perToolWhat(
                result("today", at: afternoon),
                tool: "mail",
                display: DateDisplay(clock: afternoon)
            )
                == "Nothing recorded in mail today.")
        }
    }

    @Suite("headers")
    struct Headers {
        @Test("today's entries have no header")
        func todayNoHeader() throws {
            let out = try ActivityLogFormatter.suiteWhat(
                result("today", at: afternoon, entries: [entry(at: pinnedClock(2026, 11, 28, 10))]),
                display: DateDisplay(clock: afternoon)
            )
            #expect(!out.hasPrefix("Today"))
        }

        @Test("yesterday's entries are headed 'Yesterday'")
        func yesterday() throws {
            let out = try ActivityLogFormatter.suiteWhat(
                result("yesterday", at: afternoon, entries: [entry(at: pinnedClock(2026, 11, 27, 10))]),
                display: DateDisplay(clock: afternoon)
            )
            #expect(out.hasPrefix("Yesterday\n"))
        }

        @Test("just after midnight, the day you're in is headed by its date")
        func nightOwl() throws {
            let out = try ActivityLogFormatter.suiteWhat(
                result("today", at: oneAM, entries: [entry(at: pinnedClock(2026, 11, 27, 22))]),
                display: DateDisplay(clock: oneAM)
            )
            #expect(out.hasPrefix("Fri, Nov 27\n"))
        }

        @Test("a substituted recent session is headed by its date")
        func substituted() throws {
            let fourAM = pinnedClock(2026, 11, 28, 4)
            let out = try ActivityLogFormatter.suiteWhat(
                result("today", at: fourAM, entries: [entry(at: pinnedClock(2026, 11, 28, 1))], dayShown: midnight(2026, 11, 27)),
                display: DateDisplay(clock: fourAM)
            )
            #expect(out.hasPrefix("Fri, Nov 27\n"))
        }

        @Test("a multi-day range heads each day the way a person would say it")
        func multiDay() throws {
            let out = try ActivityLogFormatter.suiteWhat(
                result("nov 25 to nov 28", at: afternoon, entries: [
                    entry(at: pinnedClock(2026, 11, 25, 10)), entry(at: pinnedClock(2026, 11, 28, 10))
                ]),
                display: DateDisplay(clock: afternoon)
            )
            #expect(out.hasPrefix("Wed, Nov 25\n") && out.contains("\nToday\n"))
        }

        @Test("a multi-day range ends with how many days had activity")
        func footer() throws {
            let out = try ActivityLogFormatter.suiteWhat(
                result("nov 26 to nov 28", at: afternoon, entries: [entry(at: pinnedClock(2026, 11, 28, 10))]),
                display: DateDisplay(clock: afternoon)
            )
            #expect(out.hasSuffix("1 of 3 days recorded."))
        }
    }

    @Suite("entry lines")
    struct Lines {
        @Test("an entry shows its time in the display's time form")
        func time() throws {
            let out = try ActivityLogFormatter.perToolWhat(
                result("today", at: afternoon, entries: [entry(at: pinnedClock(2026, 11, 28, 10))]),
                tool: "reminders", display: DateDisplay(clock: afternoon)
            )
            #expect(out.hasPrefix(" 10:00\u{202F}AM  add     Pay rent"))
        }
    }
}
