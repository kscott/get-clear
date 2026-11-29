// ListHandler.swift
// Handlers for: list, today, week.

import Foundation
import GetClearKit

// MARK: - handleList

public func handleList(
    args: [String], store: any CalendarStore, calFilter: String?, config: CalendarConfig, clock: Clock = .system
) async throws -> String {
    let parsed = try parseCommand(
        Array(args.dropFirst()), shape: CalendarCommandShapes.list, wrapError: CalendarHandlerError.init
    )
    guard let rangeStr = parsed.bareDateRange else {
        throw CalendarHandlerError("provide a range (e.g. today, week, 7d, \"march 15 to march 20\")")
    }
    let range = try parseRange(rangeStr, clock: clock, outlook: .ahead)
    return try await fetchAndFormat(store: store, calFilter: calFilter, config: config, range: range, clock: clock)
}

// MARK: - handleToday

public func handleToday(
    args: [String], store: any CalendarStore, calFilter: String?, config: CalendarConfig, clock: Clock = .system
) async throws -> String {
    _ = try parseCommand(
        Array(args.dropFirst()), shape: CalendarCommandShapes.today, wrapError: CalendarHandlerError.init
    )
    let range = literalRange("today", clock: clock)
    let ids = try await resolvedIdentifiers(calFilter: calFilter, config: config, store: store)
    let evts = try await store.fetchEvents(in: range.interval, calendarIdentifiers: ids)
    if evts.isEmpty { return "No events today." }
    let display = DateDisplay(clock: clock)
    return formatFlat(evts, showHeader: true, header: display.header(range.start), display: display)
}

// MARK: - handleWeek

public func handleWeek(
    args: [String], store: any CalendarStore, calFilter: String?, config: CalendarConfig, clock: Clock = .system
) async throws -> String {
    _ = try parseCommand(
        Array(args.dropFirst()), shape: CalendarCommandShapes.week, wrapError: CalendarHandlerError.init
    )
    let range = literalRange("week", clock: clock)
    let ids = try await resolvedIdentifiers(calFilter: calFilter, config: config, store: store)
    let evts = try await store.fetchEvents(in: range.interval, calendarIdentifiers: ids)
    if evts.isEmpty { return "No events this week." }
    return formatGrouped(evts, display: DateDisplay(clock: clock))
}

// MARK: - Shared

/// An empty result says what's missing, then when (spec 019 FR-006): "No events Friday.",
/// "No events Nov 20 – Nov 28."
private func fetchAndFormat(
    store: any CalendarStore, calFilter: String?, config: CalendarConfig, range: ParsedRange, clock: Clock
) async throws -> String {
    let ids = try await resolvedIdentifiers(calFilter: calFilter, config: config, store: store)
    let evts = try await store.fetchEvents(in: range.interval, calendarIdentifiers: ids)
    let display = DateDisplay(clock: clock)
    if evts.isEmpty { return "No events \(display.range(range))." }
    if range.isSingleDay {
        let header = display.header(range.start, specific: range.name == nil)
        return formatFlat(evts, showHeader: true, header: header, display: display)
    }
    return formatGrouped(evts, display: display)
}

/// Resolves `calFilter` to calendar identifiers, or nil when no filter is set. Throws, naming
/// the filter, when it's set but matches no calendars (FR-024) — never silently proceeds with
/// an empty or all-calendars fallback.
func resolvedIdentifiers(calFilter: String?, config: CalendarConfig, store: any CalendarStore) async throws -> [String]? {
    guard let calFilter else { return nil }
    let cals = try await store.fetchCalendars()
    let ids = resolveCalendarIdentifiers(filter: calFilter, calendars: cals, config: config)
    if ids?.isEmpty == true {
        throw CalendarHandlerError("No calendars matched filter '\(calFilter)'")
    }
    return ids
}

/// Resolves an optional bareDateRange string to a ParsedRange, defaulting to 30 days when
/// absent. Throws, naming the string, when it's present but unparseable (FR-024) — never
/// silently falls back to the default.
func resolvedRange(_ rangeStr: String?, clock: Clock) throws -> ParsedRange {
    guard let rangeStr else { return literalRange("30d", clock: clock) }
    return try parseRange(rangeStr, clock: clock, outlook: .ahead)
}

/// Parses a hardcoded range literal ("today", "week", "30d", "90d", …) that must always
/// succeed — never user input. Crashes with a clear message if it doesn't, since that would
/// mean the literal itself is wrong, not a runtime data problem worth a thrown error.
/// Calendar views look ahead, so just after midnight "today" is the calendar day.
func literalRange(_ s: String, clock: Clock) -> ParsedRange {
    do {
        return try parseRange(s, clock: clock, outlook: .ahead)
    } catch {
        preconditionFailure("'\(s)' is a hardcoded range literal and must always parse: \(error)")
    }
}
