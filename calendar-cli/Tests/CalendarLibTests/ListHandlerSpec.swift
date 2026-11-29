import CalendarLib
import Foundation
import Testing

@Suite("handleList")
struct ListHandlerTests {
    let store = SpyCalendarStore()
    let config = CalendarConfig.empty

    @Test("throws when no range argument is given")
    func throwsWithoutRange() async {
        await #expect(throws: (any Error).self) {
            try await handleList(args: ["list"], store: store, calFilter: nil, config: config)
        }
    }

    @Test("throws for an unrecognised range string")
    func throwsForUnrecognisedRange() async {
        await #expect(throws: (any Error).self) {
            try await handleList(args: ["list", "notarange"], store: store, calFilter: nil, config: config)
        }
    }

    @Test("a calendar filter narrows the search to that subset's calendars")
    func calendarFilter() async throws {
        let config = CalendarConfig(subsets: ["work": ["Work"]])
        _ = try await handleList(args: ["list", "7d"], store: store, calFilter: "work", config: config,
                                 clock: pinnedClock(2026, 11, 28, 16))
        #expect(store.eventQueries.first?.calendarIdentifiers == ["id-work"])
    }

    @Test("a typed range that's empty is named by its dates")
    func emptyTypedRange() async throws {
        store.events = []
        let out = try await handleList(args: ["list", "nov 20 to nov 28"], store: store, calFilter: nil, config: config,
                                       clock: pinnedClock(2026, 11, 28, 16))
        #expect(out == "No events Nov 20 – Nov 28.")
    }

    @Test("a range across years that's empty carries both years")
    func emptyAcrossYears() async throws {
        store.events = []
        let out = try await handleList(args: ["list", "dec 20 to jan 5"], store: store, calFilter: nil, config: config,
                                       clock: pinnedClock(2026, 11, 28, 16))
        #expect(out == "No events Dec 20, 2026 – Jan 5, 2027.")
    }

    @Test("an empty N-day window says how far ahead it looked")
    func noEventsMessage() async throws {
        store.events = []
        let out = try await handleList(args: ["list", "7d"], store: store, calFilter: nil, config: config,
                                       clock: pinnedClock(2026, 11, 28, 16))
        #expect(out == "No events in the next 7 days.")
    }

    @Test("returns event title when events exist")
    func returnsEventTitle() async throws {
        store.events = [makeEvent(title: "Sprint Review")]
        let out = try await handleList(args: ["list", "7d"], store: store, calFilter: nil, config: config)
        #expect(out.contains("Sprint Review"))
    }

    @Test("returns grouped output for a multi-day range")
    func groupedOutputMultiDay() async throws {
        store.events = [makeEvent(title: "Day 1"), makeEvent(title: "Day 2", dayOffset: 3)]
        let out = try await handleList(args: ["list", "7d"], store: store, calFilter: nil, config: config)
        #expect(out.contains("Day 1"))
        #expect(out.contains("Day 2"))
    }

    @Test("returns flat output with a day header for a single-day range")
    func flatOutputSingleDay() async throws {
        store.events = [makeEvent(title: "Standup")]
        let out = try await handleList(args: ["list", "today"], store: store, calFilter: nil, config: config)
        #expect(out.contains("Standup"))
    }

    @Test("throws naming the filter when calFilter matches no calendars")
    func throwsForUnmatchedCalFilter() async {
        let err = await #expect(throws: CalendarHandlerError.self) {
            try await handleList(args: ["list", "7d"], store: store, calFilter: "nonexistent", config: config)
        }
        #expect(err?.description.contains("nonexistent") == true)
    }
}
