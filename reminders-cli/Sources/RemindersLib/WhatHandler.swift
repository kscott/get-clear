// WhatHandler.swift
// Handles the `reminders what` command — reminders activity from the log.

import Foundation
import GetClearKit

public func handleWhat(args: [String], clock: Clock = .system) async throws -> String {
    let result = try ActivityQuery.resolve(trailingArgs: args, tool: "reminders", clock: clock)
    return ActivityLogFormatter.perToolWhat(result, tool: "reminders", display: DateDisplay(clock: clock))
}
