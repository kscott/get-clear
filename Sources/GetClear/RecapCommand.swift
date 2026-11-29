// RecapCommand.swift
// Displays a recap of what happened across all Get Clear tools.

import CalendarStoreFactory
import Foundation
import GetClearKit
import ReminderStoreFactory

func handleRecap(args: [String], clock: Clock = .system) async throws {
    var config = loadGetClearConfig()
    if !config.isRecapConfigured {
        print("First, choose which calendars to include in recap.\n")
        guard await pickAndSaveCalendars() else { exit(0) }
        config = loadGetClearConfig()
        guard config.isRecapConfigured else { exit(0) }
        print("")
    }

    let parsed = try parseCommand(
        Array(args.dropFirst()), shape: GetClearCommandShapes.recap, wrapError: GetClearError.init
    )
    // Looking back: just after midnight the default range is the day you're in, and the
    // FR-018 fallback can substitute a recent session when that day has nothing yet.
    let activity = try ActivityQuery.resolve(rangeText: parsed.bareDateRange, tool: nil, clock: clock)
    let calendars = try? await makeCalendarStore()
    let reminders = await makeReminderStore()
    let result = await RecapAggregator.fetch(
        in: activity.span(calendar: clock.calendar), calendars: calendars, reminders: reminders,
        calendarNames: config.recapCalendars, clock: clock
    )
    print(formatRecap(result, activity: activity, display: DateDisplay(clock: clock)))
}
