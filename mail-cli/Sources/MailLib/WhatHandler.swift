// WhatHandler.swift
// Handles the `mail what` command — reports recent mail activity from the log.

import Foundation
import GetClearKit

public func handleWhat(args: [String], clock: Clock = .system) throws -> String {
    let result = try ActivityQuery.resolve(trailingArgs: args, tool: "mail", clock: clock)
    return ActivityLogFormatter.perToolWhat(result, tool: "mail", display: DateDisplay(clock: clock))
}
