# Survey: Spec 019 — Resolved Dates and the Night-Owl Window

**Date**: 2026-11-28 · **Branch**: `019-resolved-dates` · Run after `/speckit.specify`, before `/speckit.plan`.

## What exists

- **One day grammar.** `GetClearKit/DayPhrase.swift` holds `DayReference` (`.fixed` / `.yearless` / `.weekday`) and `parseDayPhrase` (#211). `today`, `tomorrow` and `yesterday` become `.fixed(now ± n)` inside the parser (`:71-73`), so the phrase is gone before the caller can apply a reading.
- **Two wrappers.** `DateParser.parseDate(_:now:)` handles due dates and times; a bare time uses `now` at `:40`. `RangeParser.parseRange(_:now:)` handles spans and "X to Y"; `week` and `month` are inline switch cases (`:69-97`), with no `year`. Week start already follows `Calendar.current.firstWeekday`, which reads the System Settings value (2 = Monday on primo).
- **Six formatters that disagree** (FR-003's target):

  | Formatter | Location | Form | Used for |
  |---|---|---|---|
  | `formatDate` | `DateParser.swift:97` | `.medium` | reminder confirmations and stored-date rows |
  | `formatRangeDescription` | `RangeParser.swift:140` | single day `EEEE, MMMM d`; range `MMM d`, years only when the ends differ | ranges |
  | `dayHeaderFormatter` | `EventFormatter.swift:15` | `EEEE, MMMM d` | calendar day headers |
  | `shortDateFormatter` | `EventFormatter.swift:33` | `EEE MMM d`, no year | calendar `add` / `remove` confirmations |
  | `eventDetailDateFormatter` | `EventFormatter.swift:39` | `EEE MMM d, yyyy` | calendar `show` |
  | `ActivityLogFormatter.dateHeader` | `ActivityLogFormatter.swift:154` | `EEEE MMMM d` | `what` headers |

  Times use `h:mm a` in some places and `h:mma` in others (`ActivityLogFormatter.swift:160`, `TimespanFormatter.swift:53`). `MailFormatter.swift:24` has its own `formatDate(String)`, so avoid that name.
- **Seven copies of the `what` / `recap` preamble.** Each joins the args, calls `parseRange`, checks `rangeStr == "today"`, and tracks `dateUsed`:
  - the five tools' `WhatHandler`s
  - `Sources/GetClear/WhatCommand.swift:8-21`
  - `RecapCommand.swift:22-43`

  Output then echoes the typed text: `ActivityLogFormatter.swift:53-55,68-73` and `RecapFormatter.swift:61-64`. #40 already names the extraction (`runWhatCommand`, see `RemindersLib/WhatHandler.swift:2`).
- **"Now" can be injected at the parsers but no handler passes it.** Every handler calls `Date()` and `Calendar.current`. `parseRange(trailingArgs:)` has no `now` parameter. Handler-level tests can't pin a clock today.

## Abstractions the design should introduce

1. **A clock (now + calendar)** passed into handlers as a parameter with a default. It can't be an env var or an argument: the constitution says timestamps come from the system clock. It makes SC-003, SC-004 and the past-due check testable, and lets the Sunday-start week test inject a calendar.
2. **A reading the caller asks for.** FR-011 needs each caller to say "look back at the day I'm in" or "the calendar day". This means `parseDayPhrase` keeps `today` / `tomorrow` / `yesterday` as phrases, resolved against an anchor day computed with `cal.date(byAdding: .day…)`, never by subtracting 86400 seconds (DST). The named 2am boundary (FR-012) lives beside it.
3. **Spans as data**: unit (`week` / `month` / `year`) with an offset (-1, 0, +1). It adds `year` (FR-009b) without new switch cases and gives the FR-009a turnover rule one place to live.
4. **One display formatter** in GetClearKit for FR-001 and FR-004, taking the clock so it knows the current year. Add it as a new function; editing `formatDate` would also change stored-date list views, which the spec leaves out of scope.
5. **A shared activity query** (#40), resolving the range, `dateUsed` and entries, which the formatters consume. It removes seven copies and the `rangeStr == "today"` checks, so the typed text no longer reaches output.
6. **A reminders due-date check** (FR-017 / FR-018), shared by `add` and `change`.

## Seams and risks

- **Refuse before any store call.** `reminders add` calls `fetchLists()` and `defaultList()` over XPC (`AddHandler.swift:11,16`) before it parses the date (`:21`). Parse and refuse first, so rejected input costs no helper round trip or permission prompt.
- **Resolve once per command.** `reminders change` parses the date twice (`ChangeHandler.swift:19`, `ReminderChangeParsing.swift:83`) with separate `Date()` calls, so at 1:59:59 they can land on opposite sides of the window.
- **Date-only versus timed past checks.** `ParsedDate` gives a date-only due a 9:00 default. The past check must compare days when `hasTime` is false, or `today` would be refused after 9am (FR-020).
- **Look-back ranges must include the minutes after midnight.** Activity files are named by calendar date and filtered by timestamp (`ActivityLogReader.swift:46-47`). A look-back Friday range ending at Fri 23:59 would drop 12:00–12:30am Saturday, which the person thinks of as Friday night. A look-back range for the day you're in should run until now.
- **`entriesForDisplay` returns `now` as `dateUsed` when it finds entries** (`ActivityLogReader.swift:81`), so a shifted range would be headed "Saturday". Its 3-hour last-active-day fallback (`:84-127`) overlaps the window and needs a stated relationship to it.
- **Headers are suppressed by `isDateInToday(dateUsed)` against the real clock** (`ActivityLogFormatter.swift:31,59`; `RecapFormatter.swift:58`). That conflicts with "always name the day" (US2 scenario 5).
- **Calendar misses don't name the range.** `show` and `remove` say only `Not found: X` (`ShowHandler.swift:19`, `RemoveHandler.swift:19`). `calendar week` prints `No events this week` (`ListHandler.swift:49`).
- **Tests that pin today's exact strings:**
  - `RangeParserSpec.swift:434-455`
  - `ReminderFormatterSpec.swift:27,117,185-190`
  - `ChangeCommandSpec.swift:135-183`
  - `WeekHandlerSpec.swift:14`

  `ChangeCommandSpec` also uses dates that are now in the past (`2026-04-15`, `2026-05-01`) and `"3pm"`, which break or flake under FR-017. Specs using relative words against the real clock need pinning: `reminders AddHandlerSpec.swift:38`, `calendar AddHandlerSpec.swift:26,55`. There is no `ActivityLogFormatterSpec` yet, and `Tests/GetClearTests` has no `what` / `recap` specs.
- **Constraints:**
  - no flags or off switch
  - refusals go to stderr via `fail()` with a non-zero exit
  - dates are dim metadata (three-level color)
  - `what` / `recap` never write
  - new shared code goes in GetClearKit, which is Foundation-only
  - decisions are recorded in ARCHITECTURE.md beside the #211 entry

## Decisions for the plan

1. **`reminders change "X" due 3pm`** currently keeps the reminder's day and replaces only the time (`ReminderChangeParsing.swift:85-92`). FR-019 says a bare time means today. → Ken
2. Look-back "day you're in" ranges run until now. → recommended
3. The last-active-day fallback stays for the hours after the window (2am onward), and inside the window the look-back anchor replaces it. → recommended
4. `calendar week` / `calendar today` empty and header text come under FR-008. → recommended
5. Extract the `what` / `recap` preamble (#40) inside this feature, since FR-007 can't be met at seven call sites cleanly. → recommended

## Side finding (not this feature)

`<tool> what` with no range calls `entriesForDisplay` with `tool: nil` (`ActivityLogReader.swift:72-78`), so `calendar what` may show every tool's activity, not just calendar's. File separately.
