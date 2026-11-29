import CalendarLib
import Foundation
import GetClearKit
import Testing

@Suite("handleAdd")
struct AddHandlerTests {
    let store = SpyCalendarStore()
    let config = CalendarConfig.empty

    @Suite("the confirmation (Sat, Nov 28, 2026, 4pm)")
    struct Confirmation {
        let store = SpyCalendarStore()
        let clock = pinnedClock(2026, 11, 28, 16)

        private func add(_ when: String) async throws -> String {
            try await handleAdd(args: ["add", "Dentist", when], store: store, calFilter: nil, config: .empty, clock: clock)
        }

        @Test("a weekday this week reads as its name, with the start and end times")
        func weekdayWithTime() async throws {
            #expect(try await add("friday 2pm") == "Added: Dentist · Friday at 2:00\u{202F}PM – 3:00\u{202F}PM (Work)")
        }

        @Test("a date next year reads as that date with the year, all day")
        func allDayNextYear() async throws {
            #expect(try await add("march 15") == "Added: Dentist · Mon, Mar 15, 2027, all day (Work)")
        }

        @Test("a time already past today is still added, since a past event is a real record")
        func pastTimeAccepted() async throws {
            _ = try await add("today 9am")
            #expect(store.addedItems.count == 1)
        }
    }

    @Test("throws when no title is given")
    func throwsWithoutTitle() async {
        await #expect(throws: (any Error).self) {
            try await handleAdd(args: ["add"], store: store, calFilter: nil, config: config)
        }
    }

    @Test("throws for an unrecognised date/time string")
    func throwsForUnrecognisedDateTime() async {
        await #expect(throws: (any Error).self) {
            try await handleAdd(args: ["add", "Meeting", "notadate"], store: store, calFilter: nil, config: config)
        }
    }

    @Test("calls store.add with the correct event title")
    func callsStoreAddWithTitle() async throws {
        _ = try await handleAdd(args: ["add", "Sprint Planning", "tomorrow 10am"], store: store, calFilter: nil, config: config)
        #expect(store.addedItems.first?.title == "Sprint Planning")
    }

    @Test("returns a confirmation containing the event title")
    func returnsConfirmationWithTitle() async throws {
        let out = try await handleAdd(
            args: ["add", "Sprint Planning", "tomorrow 10am"],
            store: store,
            calFilter: nil,
            config: config
        )
        #expect(out.contains("Sprint Planning"))
    }

    @Test("defaults to today when no date is given")
    func defaultsToToday() async throws {
        _ = try await handleAdd(args: ["add", "Quick Check"], store: store, calFilter: nil, config: config)
        #expect(store.addedItems.first?.title == "Quick Check")
    }

    @Test("sets all-day flag for a date-only input")
    func setsAllDayForDateOnly() async throws {
        _ = try await handleAdd(args: ["add", "Holiday", "april 30"], store: store, calFilter: nil, config: config)
        #expect(store.addedItems.first?.isAllDay == true)
    }

    @Test("clears all-day flag for a timed input")
    func clearsAllDayForTimed() async throws {
        _ = try await handleAdd(args: ["add", "Meeting", "tomorrow 2pm"], store: store, calFilter: nil, config: config)
        #expect(store.addedItems.first?.isAllDay == false)
    }

    @Test("throws naming the filter when calFilter matches no calendars, and adds nothing")
    func throwsForUnmatchedCalFilter() async {
        let err = await #expect(throws: CalendarHandlerError.self) {
            try await handleAdd(args: ["add", "Meeting"], store: store, calFilter: "nonexistent", config: config)
        }
        #expect(err?.description.contains("nonexistent") == true)
        #expect(store.addedItems.isEmpty)
    }
}
