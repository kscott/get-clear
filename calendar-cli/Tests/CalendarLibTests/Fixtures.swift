// Fixtures.swift
// Shared test data for CalendarLibTests.

import CalendarLib
import Foundation
import GetClearKit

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

// MARK: - Shared calendar constants

let workCal = CalendarItem(identifier: "id-work", title: "Work", source: "iCloud")
let personalCal = CalendarItem(identifier: "id-personal", title: "Personal", source: "iCloud")

// MARK: - Event factory

func makeEvent(
    identifier: String = "evt-1",
    title: String = "Team Sync",
    startHour: Int = 10,
    endHour: Int = 11,
    dayOffset: Int = 0,
    isAllDay: Bool = false,
    calendarTitle: String = "Work",
    calendarIdentifier: String? = "id-work",
    calendarColor: String? = nil,
    location: String? = nil,
    notes: String? = nil,
    url: URL? = nil,
    attendees: [AttendeeItem] = []
) -> EventItem {
    let cal = Calendar.current
    let day = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: Date()))!
    let base = cal.dateComponents([.year, .month, .day], from: day)

    let startDate: Date
    let endDate: Date?
    if isAllDay {
        startDate = cal.startOfDay(for: day)
        endDate = cal.date(byAdding: DateComponents(day: 1, second: -1), to: startDate)
    } else {
        var sc = base
        sc.hour = startHour
        sc.minute = 0
        var ec = base
        ec.hour = endHour
        ec.minute = 0
        startDate = cal.date(from: sc)!
        endDate = cal.date(from: ec)!
    }

    return EventItem(
        identifier: identifier,
        title: title,
        startDate: startDate,
        endDate: endDate,
        isAllDay: isAllDay,
        calendarTitle: calendarTitle,
        calendarIdentifier: calendarIdentifier,
        calendarColor: calendarColor,
        location: location,
        notes: notes,
        url: url,
        attendees: attendees
    )
}

func ambiguousEvents(title: String = "All Hands") -> [EventItem] {
    [makeEvent(identifier: "evt-a", title: title, dayOffset: 0),
     makeEvent(identifier: "evt-b", title: title, dayOffset: 7)]
}

// MARK: - SpyCalendarStore

final class SpyCalendarStore: CalendarStore {
    var calendars: [CalendarItem] = [workCal, personalCal]
    var events: [EventItem] = []

    var addedItems: [EventItem] = []
    var removedIds: [String] = []
    var eventQueries: [(range: DateInterval, calendarIdentifiers: [String]?)] = []

    func fetchCalendars() async throws -> [CalendarItem] {
        calendars
    }

    func fetchEvents(in range: DateInterval, calendarIdentifiers: [String]?) async throws -> [EventItem] {
        eventQueries.append((range, calendarIdentifiers))
        return events
    }

    func add(_ item: EventItem) async throws -> EventItem {
        addedItems.append(item)
        return item
    }

    func remove(identifier: String) async throws {
        removedIds.append(identifier)
    }
}
