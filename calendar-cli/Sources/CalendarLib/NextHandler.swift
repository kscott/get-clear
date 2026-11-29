// NextHandler.swift

import Foundation
import GetClearKit

public func handleNext(
    args: [String], store: any CalendarStore, calFilter: String?, config: CalendarConfig, clock: Clock = .system
) async throws -> String {
    let parsed = try parseCommand(
        Array(args.dropFirst()), shape: CalendarCommandShapes.next, wrapError: CalendarHandlerError.init
    )
    let n: Int
    if let countStr = parsed.identifiers.first {
        guard let count = Int(countStr) else {
            throw CalendarHandlerError("invalid count: \(countStr)")
        }
        n = count
    } else {
        n = 5
    }
    let ids = try await resolvedIdentifiers(calFilter: calFilter, config: config, store: store)
    let upcoming = try await store.fetchEvents(in: literalRange("90d", clock: clock).interval, calendarIdentifiers: ids)
        .filter { ($0.endDate ?? $0.startDate) > clock.now }
        .prefix(n)
    if upcoming.isEmpty { return "No upcoming events in the next 90 days." }
    // Each event's day as a person would say it ("Today", "Wednesday", "Sat, Dec 5"), padded
    // to the widest so the times line up.
    let display = DateDisplay(clock: clock)
    let labels = upcoming.map { display.header($0.startDate) }
    let labelWidth = labels.map(\.count).max() ?? 0
    return zip(upcoming, labels).map { e, lbl in
        let time = e.isAllDay ? "All day " : display.time(e.startDate)
        var txt = e.title
        if let loc = e.location, !loc.isEmpty {
            txt += " · " + (loc.components(separatedBy: "\n").first ?? loc)
        }
        return "\(calendarDot(hex: e.calendarColor)) \(lbl.rightPad(labelWidth))  \(time)   \(txt)"
    }.joined(separator: "\n")
}
