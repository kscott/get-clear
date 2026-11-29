// ReminderFormatter.swift
//
// Formats ReminderItem data into display strings for all reminder commands.

import Foundation
import GetClearKit

/// Metadata needed to format the display suffix for a single reminder.
public struct ReminderMeta {
    /// Due date already formatted by the caller (e.g. "Fri Apr 11 · 3:00pm"), or nil if no due date.
    public let formattedDue: String?
    public let isRepeating: Bool
    /// Raw EventKit priority integer: 0 = none, 1–4 = high, 5 = medium, 6–9 = low.
    public let priority: Int
    public let hasNote: Bool
    public let hasURL: Bool

    public init(
        formattedDue: String? = nil,
        isRepeating: Bool = false,
        priority: Int = 0,
        hasNote: Bool = false,
        hasURL: Bool = false
    ) {
        self.formattedDue = formattedDue
        self.isRepeating = isRepeating
        self.priority = priority
        self.hasNote = hasNote
        self.hasURL = hasURL
    }
}

// MARK: - metaLine (supporting type for list/find rows)

/// Returns the dim metadata suffix for a reminder, e.g. "  ·  due Fri Apr 11 · repeating · high".
/// Returns "" when no metadata fields are present.
public func metaLine(for meta: ReminderMeta) -> String {
    var parts: [String] = []
    if let due = meta.formattedDue { parts.append(due) }
    if meta.isRepeating { parts.append("repeating") }
    switch meta.priority {
    case 1 ... 4: parts.append("high")
    case 5: parts.append("medium")
    case 6 ... 9: parts.append("low")
    default: break
    }
    if meta.hasNote { parts.append("+ note") }
    if meta.hasURL { parts.append("+ url") }
    return parts.isEmpty ? "" : "  ·  " + parts.joined(separator: " · ")
}

// MARK: - Row formatters (caller prepends calendarDot)

/// A stored due date as the suite shows every date: "today", "Friday at 3:00 PM", or the
/// specific date when the friendly word wouldn't say it ("Sat, Dec 5", "Mon, Mar 15, 2027").
func dueText(_ comps: DateComponents?, display: DateDisplay) -> String? {
    guard let comps, let date = display.clock.calendar.date(from: comps) else { return nil }
    return display.dayAndTime(date, hasTime: comps.hour != nil)
}

/// Returns the formatted row for a find result — bold title + dim list + optional due.
/// The caller prepends calendarDot(hex: item.list.color).
public func formatFindRow(_ item: ReminderItem, display: DateDisplay = DateDisplay(clock: .system)) -> String {
    var meta = "  [\(item.list.title)]"
    if let due = dueText(item.dueDateComponents, display: display) {
        meta = "  ·  due \(due)" + meta
    }
    return "\(ANSI.bold(item.title))\(ANSI.dim(meta))"
}

/// Returns the formatted row for a list entry — bold title + dim metadata suffix.
/// The caller prepends calendarDot(hex: item.list.color, ansiEnabled:).
public func formatListRow(_ item: ReminderItem, display: DateDisplay = DateDisplay(clock: .system)) -> String {
    let meta = metaLine(for: ReminderMeta(
        formattedDue: dueText(item.dueDateComponents, display: display).map { "due \($0)" },
        isRepeating: item.hasRecurrenceRules,
        priority: item.priority,
        hasNote: item.notes != nil,
        hasURL: item.url != nil
    ))
    return "\(ANSI.bold(item.title))\(ANSI.dim(meta))"
}

// MARK: - Show formatter

/// Returns the full detail block for the `show` command.
public func formatShow(item: ReminderItem, display: DateDisplay = DateDisplay(clock: .system)) -> String {
    var lines: [String] = []
    lines.append("Title:    \(item.title)")
    lines.append("List:     \(item.list.title)")
    if let due = dueText(item.dueDateComponents, display: display) {
        lines.append("Due:      \(due)")
    }
    if let desc = item.recurrenceDescription {
        lines.append("Repeat:   \(desc)")
    }
    switch item.priority {
    case 1 ... 4: lines.append("Priority: high")
    case 5: lines.append("Priority: medium")
    case 6 ... 9: lines.append("Priority: low")
    default: break
    }
    if let notes = item.notes, !notes.isEmpty { lines.append("Note:     \(notes)") }
    if let url = item.url { lines.append("URL:      \(url)") }
    return lines.joined(separator: "\n")
}

// MARK: - Add confirmation

/// The fields of a newly-added reminder that formatAddConfirmation reports beyond title/list —
/// grouped so the function takes a data clump, not five parallel parameters (#198).
public struct AddConfirmationDetails {
    public let date: ParsedDate?
    public let recurrence: RecurrenceSpec?
    public let priority: String
    public let hasNote: Bool
    public let url: String

    public init(
        date: ParsedDate? = nil,
        recurrence: RecurrenceSpec? = nil,
        priority: String = "",
        hasNote: Bool = false,
        url: String = ""
    ) {
        self.date = date
        self.recurrence = recurrence
        self.priority = priority
        self.hasNote = hasNote
        self.url = url
    }
}

/// Returns the confirmation line printed after a reminder is successfully added.
/// The due date reads as the person would say it ("due Friday"), or as the specific date when it
/// could surprise ("due Sat, Dec 5" for next week's Saturday).
public func formatAddConfirmation(
    title: String, list: String, details: AddConfirmationDetails, display: DateDisplay = DateDisplay(clock: .system)
) -> String {
    var parts = ["Added: \(title) (in \(list))"]
    if let pd = details.date {
        parts.append("due \(display.dayAndTime(pd.date, hasTime: pd.hasTime, specific: pd.isSurprising))")
    }
    if let s = details.recurrence { parts.append(describeRecurrence(s)) }
    if !details.priority.isEmpty { parts.append("priority \(details.priority)") }
    if details.hasNote { parts.append("+ note") }
    if !details.url.isEmpty { parts.append("url \(details.url)") }
    return parts.joined(separator: " · ")
}

// MARK: - Lookup messages

public func notFoundMessage(title: String, list: String?) -> String {
    list.map { "Not found: \(title) in \($0)" } ?? "Not found: \(title)"
}

public func disambiguationMessage(title: String, matches: [ReminderItem], cmd: String) -> String {
    var lines = ["Multiple reminders named '\(title)':"]
    for m in matches {
        lines.append("  [\(m.list.title)]")
    }
    lines.append("Add the list name to narrow: reminders \(cmd) \"\(title)\" \(matches[0].list.title)")
    return lines.joined(separator: "\n")
}
