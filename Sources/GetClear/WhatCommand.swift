// WhatCommand.swift
// Displays activity across all Get Clear tools.

import Foundation
import GetClearKit

func handleWhat(args: [String], clock: Clock = .system) async throws {
    let result = try ActivityQuery.resolve(trailingArgs: args, tool: nil, clock: clock)
    print(ActivityLogFormatter.suiteWhat(result, display: DateDisplay(clock: clock)))
}
