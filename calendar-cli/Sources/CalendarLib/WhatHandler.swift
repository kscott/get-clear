// WhatHandler.swift
// Handles the `calendar what` command — calendar activity from the log.

import Foundation
import GetClearKit

public func handleWhat(args: [String], clock: Clock = .system) throws -> String {
    let result = try ActivityQuery.resolve(trailingArgs: args, tool: "calendar", clock: clock)
    return ActivityLogFormatter.perToolWhat(result, tool: "calendar", display: DateDisplay(clock: clock))
}
