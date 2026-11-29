import Foundation

/// Formats activity log entries for `what` and `get-clear what` output.
public enum ActivityLogFormatter {
    // MARK: - Per-tool `what`

    /// Format a `<tool> what [range]` result. An empty result says what's missing, then when,
    /// in friendly words unless the date could surprise (spec 019 FR-006).
    public static func perToolWhat(_ result: ActivityResult, tool: String, display: DateDisplay) -> String {
        guard !result.entries.isEmpty else { return emptyMessage(result, tool: tool, display: display) }
        return format(result, includeTool: false, display: display)
    }

    // MARK: - Suite-level `get-clear what`

    /// Format a `get-clear what [range]` result: the same structure, with a tool column.
    public static func suiteWhat(_ result: ActivityResult, display: DateDisplay) -> String {
        guard !result.entries.isEmpty else { return emptyMessage(result, tool: nil, display: display) }
        return format(result, includeTool: true, display: display)
    }

    // MARK: - Private helpers

    private static func emptyMessage(_ result: ActivityResult, tool: String?, display: DateDisplay) -> String {
        if result.isCalendarToday {
            return tool.map { "Nothing recorded in \($0) today." } ?? "Nothing recorded so far today."
        }
        let scope = tool.map { "in \($0) " } ?? ""
        return "Nothing recorded \(scope)\(display.range(result.range))."
    }

    private static func format(_ result: ActivityResult, includeTool: Bool, display: DateDisplay) -> String {
        guard result.range.isSingleDay, let day = result.dayShown else {
            return formatMultiDay(entries: result.entries, range: result.range, includeTool: includeTool, display: display)
        }
        // The calendar day needs no header. Any other day is named, as its date when the window
        // moved it or the last-active-day fallback substituted it.
        let substituted = !display.clock.calendar.isDate(day, inSameDayAs: result.range.start)
        let header = result.isCalendarToday ? nil : display.header(day, specific: result.range.name == nil || substituted)
        return formatBlock(entries: result.entries, header: header, includeTool: includeTool, display: display)
    }

    /// Format a single block of entries (one calendar day).
    private static func formatBlock(
        entries: [ActivityLogEntry], header: String?, includeTool: Bool, display: DateDisplay
    ) -> String {
        var lines: [String] = []
        if let header {
            lines.append(header)
            lines.append("")
        }
        for entry in entries {
            lines.append(formatEntry(entry, includeTool: includeTool, display: display))
        }
        return lines.joined(separator: "\n")
    }

    /// Format entries grouped by calendar day for multi-day ranges.
    private static func formatMultiDay(
        entries: [ActivityLogEntry], range: ParsedRange, includeTool: Bool, display: DateDisplay
    ) -> String {
        let cal = display.clock.calendar

        var byDay: [(Date, [ActivityLogEntry])] = []
        for entry in entries {
            let day = cal.startOfDay(for: entry.ts)
            if let last = byDay.last, cal.isDate(last.0, inSameDayAs: day) {
                byDay[byDay.count - 1].1.append(entry)
            } else {
                byDay.append((day, [entry]))
            }
        }

        var lines: [String] = []
        for (index, (day, dayEntries)) in byDay.enumerated() {
            if index > 0 { lines.append("") }
            lines.append(display.header(day))
            lines.append("")
            for entry in dayEntries {
                lines.append(formatEntry(entry, includeTool: includeTool, display: display))
            }
        }

        // Footer: X of Y days recorded. A look-back range extended past midnight (the night-owl
        // window) still covers the days up to the one you're in, not the new calendar day.
        let lastDay = cal.component(.hour, from: range.end) < Clock.nightOwlEndHour
            ? cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: range.end)) ?? range.end
            : cal.startOfDay(for: range.end)
        let totalDays = cal.dateComponents([.day], from: cal.startOfDay(for: range.start), to: lastDay)
            .day.map { $0 + 1 } ?? 1
        if totalDays > 1 {
            lines.append("")
            lines.append("\(byDay.count) of \(totalDays) days recorded.")
        }

        return lines.joined(separator: "\n")
    }

    /// Format a single log entry as a display line.
    private static func formatEntry(_ entry: ActivityLogEntry, includeTool: Bool, display: DateDisplay) -> String {
        let time = display.time(entry.ts)
        let paddedTime = String(repeating: " ", count: max(0, 8 - time.count)) + time
        let paddedCmd = entry.cmd.padding(toLength: 6, withPad: " ", startingAt: 0)

        var parts = " \(paddedTime)  \(paddedCmd)"
        if includeTool {
            let paddedTool = entry.tool.padding(toLength: 9, withPad: " ", startingAt: 0)
            parts = " \(paddedTime)  \(paddedTool)  \(paddedCmd)"
        }
        parts += "  \(entry.desc)"
        if let container = entry.container {
            parts += "  [\(container)]"
        }
        return parts
    }
}
