# Quickstart: Verifying Spec 019

## Automated (the real proof)

The night-owl window and the turnovers can only be checked with pinned clocks, and production never takes a clock from outside (constitution, "Timestamps come from the system clock"). The contracts are the fixtures:

```bash
./scripts/test --filter DayPhraseSpec       # contracts/day-resolution.md, both outlooks
./scripts/test --filter RangeParserSpec     # spans, turnover, R5 extension, year spans
./scripts/test --filter DateDisplaySpec     # contracts/date-display.md primitives, 24-hour locale
./scripts/test --filter ActivityQuerySpec   # what/recap range, headers, tool filter
./scripts/test --filter DueDateCheckSpec    # contracts/refusals.md
./scripts/test                              # everything; 0 failures
./scripts/lint
```

## By hand, on a dev build (read-only)

These only read. Confirmations and refusals that would write to Reminders or Calendar are covered by the specs, not by hand: never create test records in real stores.

```bash
swift build
.build/debug/reminders-bin list                          # due dates: "today", "Friday at 3:00 PM", "Sat, Dec 5"
.build/debug/calendar-bin list "nov 20 to today"         # specific range in the header or empty message
.build/debug/calendar-bin week                           # "Today", "Tomorrow", weekday headers
.build/debug/get-clear what "this week"
.build/debug/get-clear what "last year"                  # new span
```

## The window, by hand (optional)

After midnight, on any night:

```bash
.build/debug/get-clear what            # headed with yesterday's date, includes after-midnight activity
.build/debug/calendar-bin today        # still the new calendar day
```
