// Fixtures.swift
// Shared test data for GetClearKitTests.

import Foundation
import GetClearKit

// MARK: - Pinned clocks

/// A Gregorian calendar fixed to `en_US` in America/Denver, weeks starting Monday, so no test
/// reads the machine's locale, time zone, or first-day-of-week setting.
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

/// Midnight of a day on `calendar`, for comparing resolved days.
func midnight(_ year: Int, _ month: Int, _ day: Int, calendar: Calendar = testCalendar()) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date(timeIntervalSince1970: 0)
}
