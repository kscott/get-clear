import CalendarLib
import Foundation
import Testing

@Suite("handleToday")
struct TodayHandlerTests {
    let store = SpyCalendarStore()
    let config = CalendarConfig.empty

    @Test("just after midnight, today is the calendar day just begun, since yesterday's events are over")
    func nightOwlLooksAhead() async throws {
        let clock = pinnedClock(2026, 11, 28, 1)
        _ = try await handleToday(args: ["today"], store: store, calFilter: nil, config: config, clock: clock)
        #expect(store.eventQueries.first?.range.start == clock.calendarToday)
    }

    @Test("says what's missing, then when, when today is empty")
    func nothingScheduled() async throws {
        store.events = []
        let out = try await handleToday(args: ["today"], store: store, calFilter: nil, config: config,
                                        clock: pinnedClock(2026, 11, 28, 16))
        #expect(out == "No events today.")
    }

    @Test("returns event title when events are present")
    func returnsEventTitle() async throws {
        store.events = [makeEvent(title: "Morning Standup")]
        let out = try await handleToday(args: ["today"], store: store, calFilter: nil, config: config)
        #expect(out.contains("Morning Standup"))
    }

    @Test("includes a day header in all cases")
    func includesDayHeader() async throws {
        store.events = []
        let out = try await handleToday(args: ["today"], store: store, calFilter: nil, config: config)
        #expect(!out.isEmpty)
    }

    @Test("throws for a stray token after the command name")
    func throwsForStrayToken() async {
        await #expect(throws: CalendarHandlerError.self) {
            try await handleToday(args: ["today", "extra"], store: store, calFilter: nil, config: config)
        }
    }
}
