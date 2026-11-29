import CalendarLib
import Foundation
import GetClearKit
import Testing

@Suite("handleFind")
struct FindHandlerTests {
    let store = SpyCalendarStore()
    let config = CalendarConfig.empty

    @Test("throws when no query is given")
    func throwsWithoutQuery() async {
        await #expect(throws: (any Error).self) {
            try await handleFind(args: ["find"], store: store, calFilter: nil, config: config)
        }
    }

    @Test("says what it searched for and when, when nothing matches")
    func noEventsMatching() async throws {
        store.events = [makeEvent(title: "Team Sync")]
        let out = try await handleFind(args: ["find", "lunch", "next week"], store: store, calFilter: nil, config: config,
                                       clock: pinnedClock(2026, 11, 28, 16))
        #expect(out == "No events matching 'lunch' next week.")
    }

    @Test("returns event title when title matches query")
    func returnsTitleOnMatch() async throws {
        store.events = [makeEvent(title: "Lunch with Alice")]
        let out = try await handleFind(args: ["find", "lunch"], store: store, calFilter: nil, config: config)
        #expect(out.contains("Lunch with Alice"))
    }

    @Test("matches events whose notes contain the query")
    func matchesNotes() async throws {
        store.events = [makeEvent(title: "1:1", notes: "discuss budget")]
        let out = try await handleFind(args: ["find", "budget"], store: store, calFilter: nil, config: config)
        #expect(out.contains("1:1"))
    }

    @Test("matches a quoted multi-word query with no range")
    func matchesQuotedMultiWordQuery() async throws {
        store.events = [makeEvent(title: "Lunch with Alice")]
        let out = try await handleFind(args: ["find", "Lunch with Alice"], store: store, calFilter: nil, config: config)
        #expect(out.contains("Lunch with Alice"))
    }

    @Test("throws an unrecognised-range message instead of absorbing it into the query")
    func throwsForUnrecognisedRange() async {
        await #expect(throws: RangeParseError.unrecognised("not a range")) {
            try await handleFind(args: ["find", "dentist", "not", "a", "range"], store: store, calFilter: nil, config: config)
        }
    }
}
