// WhatHandler.swift
// Will collapse to a one-liner when GetClearKit adds runWhatCommand (#40).

import Foundation
import GetClearKit

public func handleWhat(args: [String], clock: Clock = .system) async throws -> String {
    let range = try parseRange(trailingArgs: args, default: "today", clock: clock, outlook: .back)
    let rangeStr = args.count > 1 ? Array(args.dropFirst()).joined(separator: " ") : "today"
    let isToday = rangeStr == "today"
    var dateUsed = Date()
    let entries: [ActivityLogEntry]
    if isToday {
        let result = ActivityLogReader.entriesForDisplay(in: range.start ... range.end)
        entries = result.entries
        dateUsed = result.dateUsed
    } else {
        entries = ActivityLogReader.entries(in: range.start ... range.end, tool: "reminders")
    }
    return ActivityLogFormatter.perToolWhat(
        entries: entries, range: range, rangeStr: rangeStr, tool: "reminders", dateUsed: dateUsed
    )
}
