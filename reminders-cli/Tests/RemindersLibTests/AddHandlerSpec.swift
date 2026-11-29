// AddHandlerSpec.swift

import Foundation
import GetClearKit
import RemindersLib
import Testing

@Suite("handleAdd")
struct AddHandlerTests {
    let store = SpyStore()
    /// Saturday, November 28, 2026 at 4:02pm.
    let clock = pinnedClock(2026, 11, 28, 16, 2)

    @Suite("a due date already passed is refused, before anything touches the store")
    struct PastDue {
        let store = SpyStore()
        let clock = pinnedClock(2026, 11, 28, 16, 2)

        private func refusal(_ args: [String]) async -> ReminderHandlerError? {
            await #expect(throws: ReminderHandlerError.self) {
                try await handleAdd(args: ["add", "Call Dave"] + args, store: store, clock: clock)
            }
        }

        @Test("a bare time already past today says so, with the fix")
        func bareTime() async {
            #expect(await refusal(["3pm"])?.message == #"3pm has already passed today. Use a later time, or "tomorrow 3pm"."#)
        }

        @Test("'today' with a time already past reads the same")
        func todayWithTime() async {
            #expect(await refusal(["today 3pm"])?.message == #"3pm has already passed today. Use a later time, or "tomorrow 3pm"."#)
        }

        @Test("yesterday names the day")
        func yesterday() async {
            #expect(await refusal(["yesterday"])?.message == "Fri, Nov 27 has already passed.")
        }

        @Test("an explicit past date names the day")
        func explicitPast() async {
            #expect(await refusal(["2026-11-01"])?.message == "Sun, Nov 1 has already passed.")
        }

        @Test("a refusal never reaches the store")
        func noStoreCall() async {
            _ = await refusal(["3pm"])
            #expect(store.fetchListsCalls == 0 && store.addedItems.isEmpty)
        }

        @Test("today with no time is accepted at any hour")
        func todayDateOnly() async throws {
            _ = try await handleAdd(args: ["add", "Call Dave", "today"], store: store, clock: pinnedClock(2026, 11, 28, 23, 59))
            #expect(store.addedItems.count == 1)
        }

        @Test("a later time today is accepted")
        func laterToday() async throws {
            _ = try await handleAdd(args: ["add", "Call Dave", "5pm"], store: store, clock: clock)
            #expect(store.addedItems.count == 1)
        }
    }

    @Suite("just after midnight (Sat, Nov 28, 2026, 12:30am)")
    struct NightOwl {
        let store = SpyStore()
        let clock = pinnedClock(2026, 11, 28, 0, 30)

        private func dueDay(_ phrase: String) async throws -> Int? {
            _ = try await handleAdd(args: ["add", "Call Bob", phrase], store: store, clock: clock)
            return store.addedItems.first?.dueDateComponents?.day
        }

        @Test("'tomorrow' is the day just begun")
        func tomorrow() async throws {
            #expect(try await dueDay("tomorrow") == 28)
        }

        @Test("today's weekday is the day just begun, not next week")
        func saturday() async throws {
            #expect(try await dueDay("saturday") == 28)
        }

        @Test("today's date is the day just begun, not next year")
        func nov28() async throws {
            #expect(try await dueDay("nov 28") == 28)
        }

        @Test("'today' is the calendar day, so nothing is overdue at creation")
        func today() async throws {
            #expect(try await dueDay("today") == 28)
        }

        @Test("tomorrow's confirmation shows the date, since the window moved it")
        func confirmation() async throws {
            let out = try await handleAdd(args: ["add", "Call Bob", "tomorrow"], store: store, clock: clock)
            #expect(out.hasSuffix("· due Sat, Nov 28"))
        }
    }

    @Test("returns the add confirmation including the list name")
    func returnsConfirmationWithListName() async throws {
        store.lists = [personalList]
        let out = try await handleAdd(args: ["add", "Pay rent", "list", "Personal"], store: store)
        #expect(out.contains("Pay rent"))
        #expect(out.contains("Personal"))
    }

    @Test("records the added item with the store")
    func recordsAddedItem() async throws {
        store.lists = [personalList]
        _ = try await handleAdd(args: ["add", "Pay rent", "list", "Personal"], store: store)
        #expect(store.addedItems.count == 1)
        #expect(store.addedItems[0].title == "Pay rent")
    }

    @Test("uses the default list when no list is specified")
    func usesDefaultList() async throws {
        store.lists = [personalList]
        _ = try await handleAdd(args: ["add", "Pay rent"], store: store)
        #expect(store.addedItems[0].list.title == "Personal")
    }

    @Test("sets the due date when a due option is provided")
    func setsDueDate() async throws {
        store.lists = [personalList]
        _ = try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "due", "friday"], store: store, clock: clock)
        #expect(store.addedItems[0].dueDateComponents != nil)
    }

    @Test("sets the due date from a bare leading date")
    func setsDueDateFromBareDate() async throws {
        store.lists = [personalList]
        _ = try await handleAdd(args: ["add", "Pay rent", "friday"], store: store, clock: clock)
        #expect(store.addedItems[0].dueDateComponents != nil)
    }

    @Test("sets the recurrence when a repeat option is provided")
    func setsRecurrence() async throws {
        store.lists = [personalList]
        _ = try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "repeat", "monthly"], store: store)
        #expect(store.addedItems[0].recurrenceSpec != nil)
    }

    @Test("sets the priority when a recognized priority value is provided")
    func setsRecognizedPriority() async throws {
        store.lists = [personalList]
        _ = try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "priority", "high"], store: store)
        #expect(store.addedItems[0].priority == 1)
    }

    @Test("throws with an unrecognized repeat message when the recurrence string is invalid")
    func throwsUnrecognizedRepeat() async {
        store.lists = [personalList]
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "repeat", "fortnightly"], store: store)
        }
        #expect(err?.message.contains("fortnightly") == true)
    }

    @Test("throws when no title argument is provided")
    func throwsWithoutTitle() async {
        await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add"], store: store)
        }
    }

    @Test("throws unknownKeyword-derived message for a misspelled keyword")
    func throwsForUnknownKeyword() async {
        store.lists = [personalList]
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "priorty", "high"], store: store)
        }
        #expect(err?.message.contains("priorty") == true)
    }

    @Test("throws missingValue-derived message for a keyword with no value")
    func throwsForMissingValue() async {
        store.lists = [personalList]
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "Pay rent", "priority"], store: store)
        }
        #expect(err?.message.contains("priority") == true)
    }

    @Test("throws duplicateKeyword-derived message when a keyword is given twice")
    func throwsForDuplicateKeyword() async {
        store.lists = [personalList, workList]
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "list", "Work"], store: store)
        }
        #expect(err?.message.contains("list") == true)
    }

    @Test("throws for a stray token after a quoted title")
    func throwsForStrayToken() async {
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "extra"], store: store)
        }
        #expect(err != nil)
    }

    @Test("throws quote-it hint when 'list' is given bare where the title belongs")
    func throwsQuoteHintForBareListAsTitle() async {
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "list"], store: store)
        }
        #expect(err?.message.contains("quote") == true)
    }

    @Test("throws unknown priority and adds nothing")
    func throwsUnknownPriority() async {
        store.lists = [personalList]
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "Pay rent", "list", "Personal", "priority", "urgent"], store: store)
        }
        #expect(err?.message.contains("urgent") == true)
        #expect(store.addedItems.isEmpty)
    }

    @Test("throws couldn't-parse-date and adds nothing for an unparseable due value")
    func throwsUnparseableDate() async {
        store.lists = [personalList]
        let err = await #expect(throws: ReminderHandlerError.self) {
            try await handleAdd(args: ["add", "Pay rent", "blurgh"], store: store)
        }
        #expect(err?.message.contains("blurgh") == true)
        #expect(store.addedItems.isEmpty)
    }
}
