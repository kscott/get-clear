// WhatHandler.swift
// Handles the `text what` command — activity log display for the text tool.

import Foundation
import GetClearKit

public func handleWhat(args: [String], clock: Clock = .system) throws -> String {
    let result = try ActivityQuery.resolve(trailingArgs: args, tool: "text", clock: clock)
    return ActivityLogFormatter.perToolWhat(result, tool: "text", display: DateDisplay(clock: clock))
}
