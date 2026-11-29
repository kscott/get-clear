import Foundation
import GetClearKit

public func handleWhat(args: [String], clock: Clock = .system) throws -> String {
    let rangeStr = args.count > 1 ? Array(args.dropFirst()).joined(separator: " ") : "today"
    let range = try parseRange(rangeStr, clock: clock, outlook: .back)
    let isToday = rangeStr == "today"
    var dateUsed = Date()
    let entries: [ActivityLogEntry]
    if isToday {
        let result = ActivityLogReader.entriesForDisplay(in: range.start ... range.end)
        entries = result.entries
        dateUsed = result.dateUsed
    } else {
        entries = ActivityLogReader.entries(in: range.start ... range.end, tool: "contacts")
    }
    return ActivityLogFormatter.perToolWhat(entries: entries, range: range, rangeStr: rangeStr,
                                            tool: "contacts", dateUsed: dateUsed)
}
