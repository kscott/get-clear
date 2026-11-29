# Research: Spec 019 — Resolved Dates and the Night-Owl Window

Decisions behind the plan. Codebase findings are in `survey.md`; this file records what was chosen and why.

## R1 — One clock per command

**Decision**: A `Clock` value (`now` + `calendar`) is read once at the top of each command and passed to every handler, parser, check, and formatter. Handlers take `clock: Clock = .system`; `main.swift` keeps calling them with no clock.

**Rationale**:
- **FR-023:** a command must resolve, check, and show dates against one reading. `reminders change` reads `Date()` twice today (survey), and at 1:59:59 those reads can straddle the window.
- **SC-003 / SC-004:** pinned clocks are only possible at handler level if the clock is a parameter.
- **Constitution, "Timestamps come from the system clock":** the default is the system clock, and no caller (env var, argument, config) can supply one. Only tests construct a pinned `Clock`.

**Alternatives**:
- **A global or overridable "current time":** rejected. It's shared mutable state, which breaks parallel tests.
- **Passing `now` and `calendar` separately:** rejected. They're a data clump (ARCHITECTURE.md, "Watch for data clumps"), and the Sunday-start test needs a calendar to travel with the time.

## R2 — The window lives in the clock, as two "todays"

**Decision**: `Clock` exposes `calendarToday` (start of the calendar day) and `dayYoureIn`, which is the previous day between 00:00 and 01:59, otherwise `calendarToday`. The boundary is one constant, `Clock.nightOwlEndHour = 2` (FR-012). Inside the window means `calendar.component(.hour, from: now) < nightOwlEndHour`.

**Rationale**:
- **Wall clock, not seconds:** reading the hour follows the wall clock, so on a DST night the window ends when the clock first reads 2:00 (spec edge case).
- **No 86400-second arithmetic:** `dayYoureIn` is computed with `calendar.date(byAdding: .day, value: -1, …)`.

**Alternatives**: subtracting two hours from `now` before resolving. Rejected because it would also shift a bare time and `7d` windows, which FR-010 / FR-009 exclude.

## R3 — Phrases resolve against the right "today"

**Decision**: `DayReference` gains `.relative(Int)` for `today` / `tomorrow` / `yesterday`, so the phrase survives parsing. Today, `parseDayPhrase` turns them into `.fixed(now ± n)`, and the caller can't apply a reading.

Each caller passes an `Outlook`: `.ahead` (creating, calendar views) or `.back` (`what`, `recap`, a future `reminders today`). Resolution follows the FR-009 table:

| Reference | Resolves to |
|---|---|
| `.relative(0)` (`today`) | `.ahead`: `calendarToday`; `.back`: `dayYoureIn` |
| `.relative(n ≠ 0)` | `dayYoureIn + n` |
| `.weekday(w)` | next `w` strictly after `dayYoureIn` |
| `.yearless(m, d)` | this year's date if it's on or after `dayYoureIn`, otherwise next year's (FR-022 flips #211's "strictly after" to "on or after") |
| `.fixed` | unchanged |

Outside the window `dayYoureIn == calendarToday`, so this reduces to the #211 rules except FR-022.

**Rationale**: one mechanism yields every FR-009 row. Range starts keep `latestOccurrence(onOrBefore:)` (#209), extended to `.relative`, which is fixed once resolved.

**Alternatives**: a per-command lookup table in each tool. Rejected because FR-011 asks for the decision in one shared place, and the outlook is the only per-caller input.

## R4 — Spans as data, with the turnover rule

**Decision**: `Span(unit: .week | .month | .year, offset: -1 | 0 | +1)` replaces the eight inline span cases in `parseRange` and adds `year` (FR-009b). FR-009a reduces to which "today" each offset counts from:

| Offset | `.ahead` | `.back` |
|---|---|---|
| `this` (0) | unit containing `calendarToday` | unit containing `dayYoureIn` |
| `next` (+1) | unit after the one containing `dayYoureIn` | unit after the one containing `dayYoureIn` |
| `last` (−1) | unit before the one containing `calendarToday` | unit before the one containing `dayYoureIn` |

Week boundaries use the clock's calendar (first weekday from System Settings; R1). `Nd` windows stay anchored to `now`.

**Rationale**:
- Checked against every FR-009a example, at 1am Mon Nov 30, 1am Dec 1 and 1am Jan 1.
- Outside the window, both outlooks give today's answer.

## R5 — Look-back ranges run to now inside the window

**Decision**: when the outlook is `.back`, the clock is inside the window, and a range ends on `dayYoureIn`, the range's end is extended to `now`.

**Rationale**: activity files are named by calendar date and filtered by timestamp (`ActivityLogReader.swift:46-47`). Without the extension, `what` at 1am Saturday shows Friday but drops what you did from midnight to 1am, which is the same night in your head.

## R6 — One display, friendly or specific

**Decision**: `DateDisplay` in GetClearKit is the only date and time formatter (FR-003). It has three operations:
- **day:** a friendly word, or the specific date
- **day with time**
- **range**

**Specific form**:
- `setLocalizedDateFormatFromTemplate("EEEMMMd")`, or `"EEEMMMdyyyy"` when the year isn't `calendarToday`'s.
- Verified on primo: `Sat, Nov 28` and `Sat, Nov 28, 2026`.
- It's locale-aware, so other locales get their own order.

**Time**: `timeStyle = .short` in the clock's locale. Verified: `3:00 PM` on primo, `15:00` under `en_US@hours=h23`. The short style follows the Mac's 12/24-hour setting (Ken's choice "d"), which a fixed `h:mm a` ignores.

**Friendly word** for a day:
- `today`, `tomorrow`, `yesterday`
- the weekday name for 2–6 days ahead

Anything else is specific.

**Ranges**: friendly when the range came from a span or default (`today`, `this week`, `next month`, `in the next 30 days`), specific otherwise. A specific range has no weekdays, and the year is placed per FR-004.

**When to be specific** (FR-002) is decided where the date is resolved, not in the formatter. `ResolvedDay.isSurprising` is true when any of these hold:
- the window changed the anchor for this phrase
- a weekday landed seven days out
- a yearless date landed in another year
- the text was an explicit date

The formatter shows the specific form when told to. For stored dates (list rows, `show`), nothing was typed, so only the date-based friendly rule applies.

**Alternatives**: deciding "surprise" inside the formatter from the date alone. Rejected because it can't tell `saturday` on a Saturday (surprising, seven days out) from `dec 5` typed explicitly (specific because it was typed). The resolution step knows; the formatter doesn't.

## R7 — Every date formatter in the suite moves onto `DateDisplay`

**Decision**: these move onto `DateDisplay`, and `formatDate` / `formatRangeDescription` are deleted:
- `formatDate` (`DateParser.swift`)
- `formatRangeDescription` (`RangeParser.swift`)
- `EventFormatter`'s day-header, short, detail, and time formatters
- `ActivityLogFormatter.dateHeader` and its `h:mma` time
- `TimespanFormatter`'s time
- `MailFormatter.formatDate(_ iso:)`'s display half

Formatters that never reach a person stay: log file names (`yyyy-MM-dd`), ISO parsing, and JMAP wire formats.

**Rationale**: "make dates consistent" (FR-001), and SC-005, which a search for other display formatters must pass. review.md: no dead code, and removed functions go with their tests.

## R8 — The `what` / `recap` preamble becomes `ActivityQuery` (#40)

**Decision**: `ActivityQuery.resolve(rangeText:tool:clock:)` in GetClearKit returns the resolved range (outlook `.back`, R5 applied), the entries, and the day shown. All seven copies call it:
- the five tools' `WhatHandler`s
- `get-clear`'s `WhatCommand`
- `RecapCommand`

The formatters take its result, so typed text never reaches output (FR-006, SC-002), and the `rangeStr == "today"` checks are gone.

**Also fixed by construction**:
- `entriesForDisplay` returns `now` as the day used when it finds entries (survey). It now returns the range's day.
- Per-tool `what` passed `tool: nil` on the default range, so `calendar what` showed every tool's activity. `ActivityQuery` passes the tool.

**The 3-hour last-active-day fallback** (spec 001 FR-018) stays as is. Inside the window the range is already Friday, so it rarely triggers there.

**Alternatives**: fixing seven call sites in place. Rejected because it's the duplication #40 exists to remove, and FR-006 would need seven identical edits.

## R9 — Refusing a passed due date

**Decision**: `DueDateCheck` in RemindersLib takes the resolved due (day, optional time, typed time text, whether the day came from the reminder) and the clock. It throws `ReminderHandlerError` with the FR-018 / FR-020a messages.

**Where it runs**:
- `reminders add` resolves and checks the date before `store.fetchLists()`, so rejected input costs no helper round trip.
- `reminders change` resolves once, merges a time-only change onto the reminder's day (FR-020a), checks, then calls `store.update`.

**Comparisons**:
- A date-only due is compared by day: it's passed only if it's before `calendarToday` (FR-020).
- A timed due is compared with `now`.

**Rationale**:
- **Validate before the store:** the Lib handler decides, and the helper never re-resolves (`ReminderHelperRequest` carries `DateComponents`).
- **One parse:** `parseReminderChanges` takes the parsed date instead of parsing again (FR-023).

## R10 — Test pinning

**Decision**:
- Tests build `Clock(now:calendar:)` with a fixed `Calendar(identifier: .gregorian)`, an `en_US` locale, `America/Denver`, and `firstWeekday = 2`.
- The Sunday-start case sets `firstWeekday = 1`.
- The 24-hour case uses the `en_US@hours=h23` locale.

Existing specs that pass relative words against the real clock gain a pinned clock:
- reminders `AddHandlerSpec`
- calendar `AddHandlerSpec`
- `ChangeCommandSpec`, whose 2026-04 dates are now in the past and would be refused

**Rationale**: suites run in parallel, so no test may depend on the machine's clock, locale, or week start (constitution, "Tests are Swift Testing").
