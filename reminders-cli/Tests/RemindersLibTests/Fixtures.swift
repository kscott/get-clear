// Fixtures.swift
// Shared test data and mocks for RemindersLibTests.

import Foundation
import GetClearKit
import RemindersLib

// MARK: - Pinned clocks

// Same helpers as GetClearKitTests/Fixtures.swift. Test targets can't share a file without a
// new package target, so each target that pins clocks carries its own copy.

/// A Gregorian calendar fixed to `en_US` in America/Denver, weeks starting Monday.
func testCalendar(firstWeekday: Int = 2, locale: String = "en_US") -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.locale = Locale(identifier: locale)
    cal.timeZone = TimeZone(identifier: "America/Denver") ?? .current
    cal.firstWeekday = firstWeekday
    return cal
}

/// A clock pinned to a wall-clock moment on `calendar`.
func pinnedClock(
    _ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0,
    calendar: Calendar = testCalendar()
) -> Clock {
    let comps = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
    return Clock(now: calendar.date(from: comps) ?? Date(timeIntervalSince1970: 0), calendar: calendar)
}

// MARK: - SpyStore

final class SpyStore: ReminderStore {
    var lists: [ReminderList] = []
    var items: [ReminderItem] = []
    var completed: [ReminderItem] = []
    var completedRanges: [DateInterval] = []

    var addedItems: [ReminderItem] = []
    var completedIds: [String] = []
    var deletedIds: [String] = []
    var renamedItems: [(id: String, to: String)] = []
    var updatedItems: [(id: String, changes: ReminderChanges)] = []
    var fetchListsCalls = 0

    func fetchLists() async throws -> [ReminderList] {
        fetchListsCalls += 1
        return lists
    }

    func defaultList() async throws -> ReminderList {
        lists.first ?? ReminderList(title: "Reminders")
    }

    func fetchIncomplete(in list: ReminderList?) async throws -> [ReminderItem] {
        items
    }

    func fetchCompleted(in range: DateInterval) async throws -> [ReminderItem] {
        completedRanges.append(range)
        return completed
    }

    func add(_ item: ReminderItem) async throws -> ReminderItem {
        addedItems.append(item)
        return item
    }

    func update(identifier: String, changes: ReminderChanges) async throws {
        updatedItems.append((identifier, changes))
    }

    func complete(identifier: String) async throws {
        completedIds.append(identifier)
    }

    func rename(identifier: String, to title: String) async throws {
        renamedItems.append((identifier, title))
    }

    func delete(identifier: String) async throws {
        deletedIds.append(identifier)
    }
}

// MARK: - JSON round trip (spec 018: values crossing the helper connection)

func jsonRoundTrip<T: Codable>(_ value: T) throws -> T {
    try JSONDecoder().decode(T.self, from: JSONEncoder().encode(value))
}

// MARK: - Shared list constants

let testList = ReminderList(title: "Test")
let personalList = ReminderList(title: "Personal")
let workList = ReminderList(title: "Work")

// MARK: - Item factory

func ambiguousItems(title: String = "Pay rent", list: ReminderList = personalList) -> [ReminderItem] {
    [makeItem(identifier: "id-1", title: title, list: list),
     makeItem(identifier: "id-2", title: title, list: list)]
}

func makeItem(
    identifier: String = "",
    title: String = "Pay rent",
    list: ReminderList = personalList,
    dueDateComponents: DateComponents? = nil,
    priority: Int = 0,
    notes: String? = nil,
    url: URL? = nil,
    creationDate: Date? = nil,
    recurrenceDescription: String? = nil
) -> ReminderItem {
    ReminderItem(
        identifier: identifier,
        title: title,
        list: list,
        dueDateComponents: dueDateComponents,
        recurrenceDescription: recurrenceDescription,
        priority: priority,
        notes: notes,
        url: url,
        creationDate: creationDate
    )
}
