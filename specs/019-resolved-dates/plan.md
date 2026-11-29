# Implementation Plan: Dates Say What They Resolved To, Plus a Night-Owl Window

**Branch**: `019-resolved-dates` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)
**Input**: Feature specification from `/specs/019-resolved-dates/spec.md`. Codebase findings are in [survey.md](survey.md); decisions are in [research.md](research.md).

## Summary

Each command reads one `Clock` at the start and passes it everywhere (FR-023). The clock knows two "todays":
- the **calendar day**
- the **day you're in**, which is the previous day before 2am (FR-009, FR-012)

Each caller says which it wants by passing an `Outlook`:
- **`.ahead`**: creating, and calendar views
- **`.back`**: `what` and `recap`

The shared day grammar resolves every phrase and span against that. The rules (R3, R4):
- `today` survives parsing as `.relative(0)`
- weekdays and yearless dates count from the day you're in
- a yearless date that is today means today (FR-022)
- `year` joins `week` and `month` as a span
- spans at their turnover follow FR-009a

One new `DateDisplay` becomes the only date and time formatter in the suite. It shows the friendly word, or the specific `Sat, Nov 28[, 2027]` form when the resolved date is surprising, and times follow the Mac's 12- or 24-hour setting. It replaces:
- `formatDate` and `formatRangeDescription`
- calendar's day-header, short, detail, and time formatters
- the activity log's header and time formats
- `TimespanFormatter`'s time
- mail's display dates

The seven `what` / `recap` preambles collapse into `ActivityQuery` (#40), so no output echoes typed text (FR-006). Reminders refuses a due date or time that has already passed, before any write (FR-017 to FR-020a).

## Technical Context

**Language/Version**: Swift 6.0 (swift-tools-version: 6.0, language mode v5)
**Primary Dependencies**: Foundation only; Swift Testing (toolchain-bundled)
**Storage**: N/A. Reads the activity log as today, and writes nothing new.
**Testing**: Swift Testing via `./scripts/test`. Every new type is pure, and every behavior is tested with a pinned `Clock` (R10).
**Target Platform**: macOS 14+
**Project Type**: CLI suite (monorepo). Shared code goes in `GetClearKit`, and consumers are the five tool Libs plus the `get-clear` binary.
**Performance Goals**: N/A. A handful of date resolutions per command.
**Constraints**:
- GetClearKit stays Foundation-only.
- No new targets and no new flags.
- The only new vocabulary is the `year` spans.
- Production always uses the system clock.

**Scale/Scope**:
- 4 new GetClearKit files plus specs (`Clock`, `DateDisplay`, `ActivityQuery`, and spans inside `RangeParser`).
- 1 new RemindersLib file plus spec (`DueDateCheck`).
- About 25 updated source files across GetClearKit, five Libs, and `Sources/GetClear`, with their specs.
- `ARCHITECTURE.md` and `design.md` updated.

## Constitution Check

*GATE: passed before Phase 0. Re-checked after Phase 1, and it still passes.*

| Rule | Status | Notes |
|------|--------|-------|
| Tools handle what they can | ✓ PASS | A passed due date is refused with the fix in the message (`Use a later time, or "tomorrow 3pm"`), not saved silently as overdue |
| No flags | ✓ PASS | None added. The window has no off switch (FR-015) |
| No silent failures | ✓ PASS | Stops a silent failure that exists today: an overdue reminder created without a word. Every refusal is stderr plus a non-zero exit |
| Stdout / stderr split | ✓ PASS | Refusals go through the existing thrown-error → `fail()` path. Confirmations stay on stdout |
| Add and remove ship together | ✓ N/A | No new commands |
| Read-only commands never write | ✓ PASS | `ActivityQuery` only reads. `what` / `recap` stay read-only |
| The vocabulary is fixed | ✓ PASS | No new verbs. `year` joins the existing span vocabulary (`week`, `month`), a deliberate addition by Ken (FR-009b) |
| Setup is idempotent / Internal commands / Phoning home | ✓ N/A | |
| Color has exactly three levels | ✓ PASS | Dates stay dim metadata. Only their text changes |
| GetClearKit first | ✓ PASS | `Clock`, `DateDisplay`, `ActivityQuery`, and spans are in GetClearKit. Only the reminders-specific check is in RemindersLib |
| Timestamps come from the system clock | ✓ PASS | `Clock.system` is the only production source. A pinned clock exists only in tests, and no caller can pass one in (R1) |
| Tests are Swift Testing, and they are code | ✓ PASS | One `*Spec.swift` per new source, shipped in the same commit. Pinned clocks keep suites parallel-safe (R10) |

**No violations. Complexity Tracking omitted.**

## Project Structure

### Documentation (this feature)

```text
specs/019-resolved-dates/
├── spec.md, survey.md, plan.md, research.md, data-model.md, quickstart.md
├── contracts/
│   ├── day-resolution.md   # every phrase and span, both outlooks, window and turnover
│   ├── date-display.md     # exact output strings: primitives, confirmations, lists, headers
│   └── refusals.md         # every refusal message, and what is accepted
└── tasks.md                # /speckit.tasks (not created here)
```

### Source Code

New files are marked **NEW** and deletions **DELETE**; everything else is updated.

```text
Sources/GetClearKit/
  Clock.swift                 NEW     Clock, Outlook, nightOwlEndHour, calendarToday / dayYoureIn
  DayPhrase.swift             UPDATE  .relative case; resolve(clock:outlook:) → ResolvedDay; yearless ≥ (FR-022)
  DateParser.swift            UPDATE  parseDate(_:clock:outlook:); timeText + isSurprising; DELETE formatDate
  RangeParser.swift           UPDATE  Span (week/month/year × −1/0/+1); parseRange(_:clock:outlook:);
                                      ParsedRange.friendly; R5 end extension; DELETE formatRangeDescription
  DateDisplay.swift           NEW     the only display formatter (day / dayAndTime / time / range / header)
  ActivityQuery.swift         NEW     ActivityResult + resolve(rangeText:tool:clock:) (#40)
  ActivityLogReader.swift     UPDATE  entriesForDisplay takes the tool and the clock; dayShown = the range's day
  ActivityLogFormatter.swift  UPDATE  takes ActivityResult + DateDisplay; FR-006 empty messages; FR-007 headers
  TimespanFormatter.swift     UPDATE  times via DateDisplay.time

Tests/GetClearKitTests/
  ClockSpec.swift             NEW     window edges 00:00 / 01:59 / 02:00, DST nights, dayYoureIn
  DateDisplaySpec.swift       NEW     contracts/date-display.md primitives; 24-hour locale; year rules
  ActivityQuerySpec.swift     NEW     outlook .back, R5, tool filter, FR-018 fallback, dayShown
  ActivityLogFormatterSpec.swift NEW  FR-006 what rows; FR-007 headers (no spec existed for this file)
  DayPhraseSpec.swift         UPDATE  contracts/day-resolution.md, both outlooks, isSurprising
  DateParserSpec.swift        UPDATE  clock-pinned; timeText; DELETE formatDate tests
  RangeParserSpec.swift       UPDATE  spans incl. year, turnover table, Sunday-start week, friendly labels;
                                      DELETE formatRangeDescription tests
  ActivityLogSpec.swift, TimespanFormatterSpec.swift   UPDATE  pinned clock

reminders-cli/Sources/RemindersLib/
  DueDateCheck.swift          NEW     ProposedDue + checkDueNotPassed (contracts/refusals.md)
  AddHandler.swift            UPDATE  clock param; resolve + check before store.fetchLists (R9)
  ChangeHandler.swift         UPDATE  clock param; parse once; check before store.update
  ReminderChangeParsing.swift UPDATE  takes ParsedDate + clock; FR-020a merge; descriptions via DateDisplay
  ReminderFormatter.swift     UPDATE  rows, show, confirmation via DateDisplay
  WhatHandler.swift           UPDATE  → ActivityQuery

reminders-cli/Tests/RemindersLibTests/
  DueDateCheckSpec.swift      NEW     every row of contracts/refusals.md
  AddHandlerSpec, ChangeHandlerSpec, ChangeCommandSpec, ReminderFormatterSpec, WhatHandlerSpec   UPDATE

calendar-cli/Sources/CalendarLib/
  EventFormatter.swift        UPDATE  DELETE dayHeader/short/detail/time/monthDay/dayName formatters → DateDisplay
  EventDateTime.swift         UPDATE  clock + outlook through to parseSingleDate
  AddHandler / ListHandler / FindHandler / ShowHandler / RemoveHandler / NextHandler / WhatHandler   UPDATE
                                      clock param; FR-005/FR-006/FR-008 messages
calendar-cli/Tests/CalendarLibTests/   matching specs UPDATE (pinned clock; new message strings)

contacts-cli/…/WhatHandler.swift, mail-cli/…/WhatHandler.swift, text-cli/…/WhatHandler.swift   UPDATE → ActivityQuery
mail-cli/Sources/MailLib/MailFormatter.swift + FindHandler.swift   UPDATE  display dates via DateDisplay
Sources/GetClear/WhatCommand.swift, RecapCommand.swift, RecapFormatter.swift   UPDATE → ActivityQuery / DateDisplay
  (+ their specs where GetClearTests covers them; RecapFormatterSpec NEW if absent)

ARCHITECTURE.md   UPDATE  decision entry: Clock + Outlook, the window, DateDisplay, ActivityQuery, refusals
design.md         UPDATE  new "Dates" section: friendly unless surprising, the window, nothing created overdue
Package.swift     NO CHANGE
```

**Structure Decision**: every decision is pure and suite-wide, so it goes in GetClearKit, next to `DayPhrase` / `RangeParser` (the #211 precedent). The only tool-specific piece, the past-due check, goes in RemindersLib. No new package targets.

## Implementation Sequence

Dependency order: clock → resolution → display → consumers → docs. Each step ships its source and its spec together.

1. **`Clock`** with its spec (R1, R2). Edges: 00:00:00, 01:59:59, 02:00:00, the spring-forward and fall-back nights.
2. **`DayPhrase`**: `.relative`, `resolve(clock:outlook:)`, `ResolvedDay.isSurprising`, yearless ≥ (R3, FR-022). Spec covers `contracts/day-resolution.md`'s day rows.
3. **`DateParser`** takes the clock and outlook and gains `timeText` / `isSurprising`. Callers in `DateParserSpec` are pinned.
4. **`RangeParser`**: `Span` with `year`, turnover (R4), the R5 extension, `ParsedRange.friendly`. Spec covers the span and turnover rows, including the Sunday-start week.
5. **`DateDisplay`** with its spec (R6, `contracts/date-display.md` primitives, 24-hour locale).
6. **`ActivityQuery`**, then `ActivityLogReader` / `ActivityLogFormatter` onto it (R8). Then the six `what` callers and `recap`. The `rangeStr == "today"` checks are deleted.
7. **Reminders**: `DueDateCheck` (R9), then `add` and `change` (one parse, check before write), then `ReminderFormatter` / `ReminderChangeParsing` onto `DateDisplay`.
8. **Calendar**: `EventFormatter`'s formatters are deleted in favor of `DateDisplay`. Handlers get the clock and the FR-005 / FR-006 / FR-008 strings. `EventDateTime` passes the clock through.
9. **Mail** display dates, and `TimespanFormatter`, onto `DateDisplay`.
10. **Dead code**: delete `formatDate`, `formatRangeDescription`, and every replaced formatter, with their tests. Then search the tool Libs for display `DateFormatter`s, which should find none (SC-005).
11. **Docs**: an `ARCHITECTURE.md` decision entry and a `design.md` "Dates" section.
12. **Agent context, build, test, lint, coverage**: `update-agent-context.sh claude`, `./scripts/test`, `./scripts/lint`, coverage report for the touched surface.

## Risks the steps carry (from survey.md)

- **Tests that pin today's strings or use the real clock break by design.** Each step updates the specs for the files it touches. Nothing is deferred.
- **`ChangeCommandSpec` uses past dates** (2026-04) that would now be refused. It gets a pinned clock before step 7 lands.
- **The `ParsedRange` and `parseRange` signature change touches every caller.** Step 4 updates them all in one commit, so the build never breaks between commits.

## Complexity Tracking

No constitution violations requiring justification.
