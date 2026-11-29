// EventFormatter.swift
// Formats EventItem data for display output. Every date and time goes through DateDisplay.

import Foundation
import GetClearKit

// MARK: - eventLine

/// One event as a list line: time column (or "All day"), bold title, dim location.
public func eventLine(for event: EventItem, display: DateDisplay) -> String {
    let timeCol: String
    if event.isAllDay {
        timeCol = " All day              "
    } else {
        let start = display.time(event.startDate)
        let end = event.endDate.map(display.time) ?? start
        timeCol = " \(padLeft(start, to: 8)) – \(padRight(end, to: 8))  "
    }

    var label = ANSI.bold(event.title)
    if let loc = event.location, !loc.isEmpty {
        let firstLine = loc.components(separatedBy: "\n").first ?? loc
        let truncated = firstLine.count > 50 ? String(firstLine.prefix(50)) + "…" : firstLine
        label += ANSI.dim(" · " + truncated)
    }

    return "\(calendarDot(hex: event.calendarColor))\(timeCol)\(label)"
}

private func padLeft(_ s: String, to width: Int) -> String {
    String(repeating: " ", count: max(0, width - s.count)) + s
}

private func padRight(_ s: String, to width: Int) -> String {
    s + String(repeating: " ", count: max(0, width - s.count))
}

// MARK: - nextRelativeLabel

/// The day an upcoming event falls on, as `calendar next` labels it: "Today", "Tomorrow",
/// "Wednesday", "Sat, Dec 5". The caller pads the labels to one width.
public func nextRelativeLabel(for date: Date, display: DateDisplay) -> String {
    display.header(date)
}

// MARK: - Ambiguous match formatting

/// Returns the disambiguation message shown when multiple events match a title lookup.
func formatAmbiguous(_ matches: [EventItem], title: String, command: String, display: DateDisplay) -> String {
    var lines = ["Multiple events match '\(title)':"]
    for e in matches {
        let timeStr = e.isAllDay ? "all day" : display.time(e.startDate)
        lines.append("  \(display.day(e.startDate))  \(timeStr)  \(e.title)")
    }
    lines.append("Add a date to narrow the search, e.g.: calendar \(command) \"\(title)\" tomorrow")
    return lines.joined(separator: "\n")
}

// MARK: - Grouped and flat output

/// Events grouped under one header per day, worded as a person would: "Today", "Wednesday".
public func formatGrouped(_ events: [EventItem], display: DateDisplay) -> String {
    let cal = display.clock.calendar
    let grouped = Dictionary(grouping: events) { cal.startOfDay(for: $0.startDate) }
    let days = grouped.keys.sorted()
    return days.enumerated().map { i, day in
        let header = ANSI.bold(display.header(day))
        let sorted = (grouped[day] ?? []).sorted { $0.startDate < $1.startDate }
        let lines = sorted.map { eventLine(for: $0, display: display) }
        return (i > 0 ? "\n" : "") + header + "\n" + lines.joined(separator: "\n")
    }.joined()
}

public func formatFlat(_ events: [EventItem], showHeader: Bool, header: String, display: DateDisplay) -> String {
    var lines: [String] = []
    if showHeader { lines.append(header) }
    lines.append(contentsOf: events.map { eventLine(for: $0, display: display) })
    return lines.joined(separator: "\n")
}
