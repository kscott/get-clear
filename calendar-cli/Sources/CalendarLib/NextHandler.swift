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
    let now = clock.now
    let ids = try await resolvedIdentifiers(calFilter: calFilter, config: config, store: store)
    let upcoming = try await store.fetchEvents(in: literalRange("90d", clock: clock).interval, calendarIdentifiers: ids)
        .filter { ($0.endDate ?? $0.startDate) > now }
        .prefix(n)
    if upcoming.isEmpty { return "No upcoming events in the next 90 days." }
    let display = DateDisplay(clock: clock)
    let labels = upcoming.map { nextRelativeLabel(for: $0.startDate, display: display) }
    let labelWidth = labels.map(\.count).max() ?? 0
    return zip(upcoming, labels).map { e, lbl in
        let time = e.isAllDay ? "All day " : display.time(e.startDate)
        var txt = e.title
        if let loc = e.location, !loc.isEmpty {
            txt += " · " + (loc.components(separatedBy: "\n").first ?? loc)
        }
        let paddedLabel = lbl.padding(toLength: labelWidth, withPad: " ", startingAt: 0)
        return "\(calendarDot(hex: e.calendarColor)) \(paddedLabel)  \(time)   \(txt)"
    }.joined(separator: "\n")
}
