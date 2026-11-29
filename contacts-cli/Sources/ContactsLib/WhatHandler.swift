// WhatHandler.swift
// Handles the `contacts what` command — contacts activity from the log.

import Foundation
import GetClearKit

public func handleWhat(args: [String], clock: Clock = .system) throws -> String {
    let result = try ActivityQuery.resolve(trailingArgs: args, tool: "contacts", clock: clock)
    return ActivityLogFormatter.perToolWhat(result, tool: "contacts", display: DateDisplay(clock: clock))
}
