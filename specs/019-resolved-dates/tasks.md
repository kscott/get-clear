# Tasks: Dates Say What They Resolved To, Plus a Night-Owl Window

**Input**: Design documents from `/specs/019-resolved-dates/`
**Prerequisites**: plan.md ✓, spec.md ✓, survey.md ✓, research.md ✓, data-model.md ✓, contracts/ ✓

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel with other [P] tasks in the same phase (different files, no dependency on an incomplete task)
- **[Story]**: the user story the task delivers (spec.md: US1, US2, US2b, US3, US4)
- Paths are relative to the monorepo root

**Tests**: included and mandatory. The project requires one `*Spec.swift` per source file, shipped in the same commit, with Lib logic written test-first. Every date test uses a pinned `Clock` (research R10): Gregorian calendar, `en_US`, America/Denver, `firstWeekday = 2` unless the task says otherwise. No test reads the machine's clock, locale, or week start.

---

## Phase 1: Setup

- [X] T001 Confirm `./scripts/test` is green on `019-resolved-dates` and note the pass count. (A CLT "TestingMacros plugin not found" failure is the known toolchain flake; rerun.) No `Package.swift` change: every new file goes in an existing target.

---

## Phase 2: Foundational (the clock, resolution, display)

**Purpose**: every story depends on one clock per command, phrase resolution that knows the outlook, and the one display formatter. This phase also changes the `parseDate` / `parseRange` signatures, so every caller moves in the same commits and the build never breaks between them.

**⚠️ CRITICAL**: no story phase starts until this phase is complete.

- [X] T002 Write `Tests/GetClearKitTests/ClockSpec.swift`, then create `Sources/GetClearKit/Clock.swift` per data-model.md: `Clock(now:calendar:)`, `Clock.system`, `Clock.nightOwlEndHour = 2`, `isInNightOwlWindow`, `calendarToday`, `dayYoureIn`, `today(for:)`, and `enum Outlook { case ahead, back }`. Spec cases, one assertion each:
  - in the window at 00:00:00 and 01:59:59; out at 02:00:00 and 23:59:59
  - `dayYoureIn` is the previous day inside the window and `calendarToday` outside it
  - `today(for: .back)` versus `.ahead` inside the window
  - the spring-forward night (2am skipped): out at 03:00
  - the fall-back night: in at the repeated 01:30
  - `dayYoureIn` across a month and a year boundary (1am Dec 1, 1am Jan 1)
- [X] T003 Update `Sources/GetClearKit/DayPhrase.swift` and `Tests/GetClearKitTests/DayPhraseSpec.swift`:
  - add `DayReference.relative(Int)`; `parseDayPhrase` returns `.relative(0/1/−1)` for today/tomorrow/yesterday, not `.fixed`
  - add `struct ResolvedDay { date; isSurprising }` and `DayReference.resolve(_ clock: Clock, outlook: Outlook) -> ResolvedDay?` per the research.md R3 table: `.relative(0)` → `clock.today(for: outlook)`; `.relative(n)` → `dayYoureIn + n`; `.weekday` → strictly after `dayYoureIn`; `.yearless` → **on or after** `dayYoureIn` this year, else next year (FR-022)
  - `isSurprising` per data-model.md
  - `latestOccurrence(onOrBefore:clock:)` handles `.relative` like `.fixed`
  - remove `nextOccurrence(after:cal:)`, and update `parseExplicitRange` to the new API
  - spec covers every **"Outside the window"** day row of `contracts/day-resolution.md` (both outlooks, with `isSurprising`), and replaces the #211 test "today's date is next year's" with FR-022's "a yearless date that is today is today"
- [X] T004 Update `Sources/GetClearKit/DateParser.swift` and `Tests/GetClearKitTests/DateParserSpec.swift`:
  - the signature becomes `parseDate(_:clock:outlook: = .ahead)`
  - `ParsedDate` gains `timeText` (the matched time as typed, `at ` stripped) and `isSurprising` (from `ResolvedDay`; false for a bare time)
  - the day comes from `parseSingleDate`'s new clock path
  - pin every existing `DateParserSpec` case to a clock
  - add `timeText` cases (`3pm`, `3:30pm`, `at 12:15am`)
  - keep `formatDate` for now; it's deleted in T027
- [X] T005 Update `Sources/GetClearKit/RangeParser.swift` and `Tests/GetClearKitTests/RangeParserSpec.swift`:
  - add internal `Span(unit: .week | .month | .year, offset: −1 | 0 | +1)` with `resolve(_:outlook:)` per the research.md R4 table, and parse `week` / `this|next|last week|month|year` / `month` / `year` into it (FR-009b adds `year`)
  - `parseRange(_:clock:outlook:)` and `parseRange(trailingArgs:default:clock:outlook:)` replace the `now:` forms; `parseSingleDate(_:clock:outlook:)` uses `DayReference.resolve`
  - add `ParsedRange.friendly`, set per data-model.md (`today` / `Friday` / `this week` / `next month` / `this year` / `in the next N days`; nil for explicit ranges, surprising days, and cross-year)
  - R5: a `.back` range inside the window that ends on `dayYoureIn` has its `end` extended to `clock.now`
  - spec covers the outside-the-window range rows of `contracts/day-resolution.md`, year spans, and `friendly` for each
  - keep `formatRangeDescription` for now; it's deleted in T027
- [X] T006 *(Done 2026-11-28. Sources, `EventDateTimeSpec`, and `ActivityLogSpec` moved. The reminders/calendar handler specs still pass relative words on the real clock; they're pinned when T008, T010, T011, T020, and T025 rewrite them. `parseSingleDate` was replaced by a public `resolveDay(_:clock:outlook:) -> ResolvedDay` so calendar can carry `isSurprising`; `ParsedRange.friendly: String?` became `name: RangeName?`, and DateDisplay words it.)* Update every caller of `parseDate` / `parseRange` / `parseSingleDate` / `parseEventDateTime` to take a `clock: Clock = .system` handler parameter and pass `clock` plus the outlook. Read the clock once per command (FR-023): no handler calls `Date()` or `Calendar.current` for date logic. Outlook `.ahead` everywhere in this task. `what` / `recap` callers move to `ActivityQuery` with `.back` in US2b, but compile here with `.ahead` unchanged.
  - `reminders-cli/Sources/RemindersLib/{AddHandler,ChangeHandler,ReminderChangeParsing}.swift`
  - `calendar-cli/Sources/CalendarLib/{EventDateTime,AddHandler,ListHandler,FindHandler,ShowHandler,RemoveHandler,NextHandler,WhatHandler}.swift`
  - the `WhatHandler`s in contacts, mail and text
  - `Sources/GetClear/{WhatCommand,RecapCommand}.swift`
  - `ListHandler.swift`'s `literalRange` / `resolvedRange` take the clock
  - pin the clock in every spec that passed relative words against the real clock: `reminders-cli/Tests/RemindersLibTests/AddHandlerSpec.swift`, `calendar-cli/Tests/CalendarLibTests/AddHandlerSpec.swift`, `ListHandlerSpec`, `WeekHandlerSpec`, `FindHandlerSpec`, `ShowHandlerSpec`, `RemoveHandlerSpec`, `NextHandlerSpec`, `EventDateTimeSpec`, `Tests/GetClearKitTests/ActivityLogSpec.swift`
- [X] T007 Write `Tests/GetClearKitTests/DateDisplaySpec.swift`, then create `Sources/GetClearKit/DateDisplay.swift` per data-model.md:
  - `day(_:specific:)`, `dayAndTime(_:hasTime:specific:)`, `time(_:)`, `range(_:)`, `header(_:)`
  - the specific form via `setLocalizedDateFormatFromTemplate("EEEMMMd")`, or `"EEEMMMdyyyy"` when the year differs from `clock.calendarToday`'s
  - time via `timeStyle = .short` in the clock calendar's locale
  - friendly words: `today` / `tomorrow` / `yesterday`, and the weekday name for 2–6 days ahead
  - range years per FR-004
  - spec covers every row of `contracts/date-display.md` § "`DateDisplay` primitives", including the `en_US@hours=h23` 24-hour case

**Checkpoint**: `./scripts/test` is green. Output is unchanged so far, because no formatter uses `DateDisplay` yet.

---

## Phase 3: User Story 1: friendly by default, specific when the date could surprise (P1) 🎯 MVP

**Goal**: confirmations say `due Friday`, `due tomorrow at 3:00 PM`, `due Sat, Dec 5` (next week), and `due Mon, Mar 15, 2027` (next year), per FR-005.
**Independent Test**: on a pinned 4pm Sat, Nov 28, 2026 clock, every row of FR-005 and of `contracts/date-display.md` § Confirmations produces exactly its string.

- [X] T008 [US1] Update `reminders-cli/Sources/RemindersLib/ReminderFormatter.swift`: `formatAddConfirmation` takes a `DateDisplay` and renders `due <dayAndTime(..., specific: parsedDate.isSurprising)>`. Update `reminders-cli/Tests/RemindersLibTests/ReminderFormatterSpec.swift` with the reminders rows of FR-005 and the contract.
- [X] T009 [US1] Update `reminders-cli/Sources/RemindersLib/ReminderChangeParsing.swift`: `changedDue` builds its `due → …` description with `DateDisplay` (specific when surprising). Update `reminders-cli/Tests/RemindersLibTests/ChangeCommandSpec.swift` with `due → Tuesday`.
- [X] T010 [US1] Update `calendar-cli/Sources/CalendarLib/AddHandler.swift`: the confirmation is `Added: <title> · <day> at <start> – <end> (<calendar>)`, or `· <day>, all day`, per `contracts/date-display.md`, with the specific day when `isSurprising`. Update `calendar-cli/Tests/CalendarLibTests/AddHandlerSpec.swift` for both rows, plus FR-021's accepted row: `calendar add "Standup" today 9am` at 4pm creates the event (no refusal).

**Checkpoint**: US1 independently verifiable.

---

## Phase 4: User Story 2: one date form everywhere (P1)

**Goal**: stored dates (lists, `show`, calendar headers, mail) read the same as confirmations, and every display formatter in the suite is `DateDisplay` (FR-001, FR-003, SC-005).
**Independent Test**: Story 2's acceptance scenarios on a pinned clock: the `reminders list` rows block, `show` matching its row, `calendar list "7d"` headers, a cross-year range, and the 24-hour variant.

- [X] T011 [P] [US2] *(List rows now read `due …`, matching find rows and confirmations; before, they showed the bare date.)* Update `reminders-cli/Sources/RemindersLib/ReminderFormatter.swift`:
  - `formatListRow`, `formatFindRow`, and `formatShow` take a `DateDisplay` and render stored due dates with the friendly-or-specific rule (stored dates have no typed text, so the date alone decides)
  - thread the display from the handlers (`ListHandler`, `FindHandler`, `ShowHandler` in RemindersLib get the clock)
  - update `ReminderFormatterSpec` / `ListHandlerSpec` / `ShowHandlerSpec` / `FindHandlerSpec` with the Story 2 rows block
- [X] T012 [P] [US2] *(`nextRelativeLabel` returns the bare label and `NextHandler` pads to the widest. `calendar show` keeps its `Date:` label.)* Update `calendar-cli/Sources/CalendarLib/EventFormatter.swift`:
  - `formatGrouped` headers use `DateDisplay.header`
  - event lines use `DateDisplay.time`
  - `calendar show` / detail lines use `dayAndTime`
  - delete `dayHeaderFormatter`, `shortDateFormatter`, `eventDetailDateFormatter`, `timeFormatter`, `monthDayFormatter`, `dayNameFormatter`, and `formatEventTime`, and repoint their callers (`ListHandler`, `ShowHandler`, `RemoveHandler`, `NextHandler`, the ambiguous-match lists)
  - update `calendar-cli/Tests/CalendarLibTests/EventFormatterSpec.swift` and the affected handler specs, with headers `Today` / `Tomorrow` / `Wednesday` / `Sat, Dec 5`
- [X] T013 [P] [US2] *(`formatDate(_ iso:)` became `formatReceived(_:display:)`: time shown only for today and yesterday, and the column pads to its widest entry. `formatDateLong` had no callers and was deleted with its tests.)* Update `mail-cli/Sources/MailLib/MailFormatter.swift` and `FindHandler.swift`:
  - the display half of `formatDate(_ iso:)` becomes `DateDisplay`; ISO parsing stays
  - rename the remaining parse helper so no `formatDate` name is left in MailLib
  - `handleFind` takes a clock
  - update `mail-cli/Tests/MailLibTests/MailFormatterSpec.swift` and `FindHandlerSpec.swift`
- [X] T014 [P] [US2] *(Done with T017: both formatters use `DateDisplay`, and the old formatters are deleted.)* Update `Sources/GetClearKit/TimespanFormatter.swift` and `ActivityLogFormatter.swift`'s time and header helpers to use `DateDisplay.time` / `header`, and delete the `h:mma` and `EEEE MMMM d` formatters. Update `Tests/GetClearKitTests/TimespanFormatterSpec.swift`.
- [X] T015 [US2] *(Done with T019.)* Update `Sources/GetClear/RecapFormatter.swift` to render its dates and times through `DateDisplay`, and update its spec in `Tests/GetClearTests/` (create `RecapFormatterSpec.swift` if absent).

**Checkpoint**: US2 independently verifiable. A search of `*/Sources` finds `DateFormatter()` only for log file names, ISO, and wire formats.

---

## Phase 5: User Story 2b: every empty result says what and when (P1)

**Goal**: every FR-006 row exactly: what's missing, then when, with no typed text echoed. One `what` / `recap` preamble (#40).
**Independent Test**: every row of the FR-006 table on a pinned clock.

- [X] T016 [US2b] Write `Tests/GetClearKitTests/ActivityQuerySpec.swift`, then create `Sources/GetClearKit/ActivityQuery.swift` per data-model.md:
  - `ActivityQuery.resolve(rangeText:tool:clock:baseDirectory:)` with outlook `.back`
  - single-day results go through the FR-018 last-active-day fallback
  - `dayShown` is the day actually shown
  - `isCalendarToday`
  - the tool filter applies on every path (fixes the default-range `tool: nil` bug)

  Update `Sources/GetClearKit/ActivityLogReader.swift`: `entriesForDisplay` takes `tool` and `clock`, and returns the range's day (not `now`) when it finds entries. Spec covers: default range, explicit range, tool filter on the default range, the fallback, `dayShown`, using fixture log files in a temp directory.
- [X] T017 [US2b] Update `Sources/GetClearKit/ActivityLogFormatter.swift`:
  - `perToolWhat` / `suiteWhat` take an `ActivityResult` and a `DateDisplay` instead of `rangeStr` / `dateUsed`
  - empty messages per FR-006 (`Nothing recorded so far today.`, `Nothing recorded Fri, Nov 27.`, `Nothing recorded in calendar Friday.`, `Nothing recorded Nov 20 – Nov 28.`)
  - headers per FR-007 (none for the calendar day; otherwise `header`)
  - every `rangeStr == "today"` check deleted
  - create `Tests/GetClearKitTests/ActivityLogFormatterSpec.swift` covering the `what` rows of FR-006 and the header rows of `contracts/date-display.md`
- [X] T018 [P] [US2b] Rewrite the five tool `what` handlers on `ActivityQuery` + `ActivityLogFormatter`, deleting the duplicated preamble, and update each `WhatHandlerSpec`:
  - `reminders-cli/Sources/RemindersLib/WhatHandler.swift`
  - `calendar-cli/Sources/CalendarLib/WhatHandler.swift`
  - `contacts-cli/Sources/ContactsLib/WhatHandler.swift`
  - `mail-cli/Sources/MailLib/WhatHandler.swift`
  - `text-cli/Sources/TextLib/WhatHandler.swift`
- [X] T019 [US2b] *(The recap-range helper landed as `ActivityResult.span(calendar:)` in GetClearKit, tested in `ActivityQuerySpec`; `RecapFormatterSpec` is new.)* Rewrite `Sources/GetClear/WhatCommand.swift` and `RecapCommand.swift` on `ActivityQuery`:
  - recap's `effectiveRange` / `isToday` / `isDateInToday` logic becomes `ActivityResult`
  - `RecapFormatter.swift` takes the result and gives the FR-006 recap rows (`Quiet so far. Ready for the next thing.`, `Nothing recorded last week.`)
  - `RecapAggregator.swift` takes the clock instead of `Date()`
  - update the GetClear specs
- [X] T020 [US2b] *(The calendar `today` / `list` day headers moved to `DateDisplay` here too.)* Update the calendar empty messages:
  - `calendar-cli/Sources/CalendarLib/ListHandler.swift`: `No events today.`, `No events this week.`, `No events <range>.`; the `calendar today` empty case drops the header-plus-`(nothing scheduled)` form
  - `FindHandler.swift`: `No events matching '<q>' <range>.`
  - `ShowHandler.swift` / `RemoveHandler.swift`: `No event matching '<t>' <range>.`, with `in the next 30 days` for the default range (FR-008)
  - update `ListHandlerSpec`, `WeekHandlerSpec`, `FindHandlerSpec`, `ShowHandlerSpec`, `RemoveHandlerSpec` with the calendar rows of FR-006

**Checkpoint**: US2b independently verifiable. A search for `rangeStr` in `*/Sources` and `Sources/` returns nothing.

---

## Phase 6: User Story 3: just after midnight, each phrase gets the common-sense day (P2)

**Goal**: the FR-009 and FR-009a tables hold at 00:00 and 01:59, and every form gets its normal answer at 02:00.
**Independent Test**: the "Inside the window" and "Turnover" tables of `contracts/day-resolution.md`, plus Story 3's acceptance scenarios, on pinned clocks.

- [X] T021 [P] [US3] Extend `Tests/GetClearKitTests/DayPhraseSpec.swift` with every "Inside the window" day row of `contracts/day-resolution.md` at 1:00am Sat, Nov 28 (both outlooks, `isSurprising`), plus the same phrases at 02:00:00 getting their outside-the-window answers. Fix `DayPhrase.swift` for any row that fails.
- [X] T022 [P] [US3] Extend `Tests/GetClearKitTests/RangeParserSpec.swift` with every "Turnover" row of `contracts/day-resolution.md`:
  - 1am Mon Nov 30, 1am Dec 1, 1am Jan 1 2027, both outlooks
  - the Sunday-start calendar at 1am Sun Nov 29
  - the Monday-start no-turnover row
  - R5: a `.back` range ends at `now`
  - `7d` unaffected
  - turnover ranges have `friendly == nil`

  Fix `RangeParser.swift` for any row that fails.
- [X] T023 [US3] *(The ActivityQuery, reminders add, and formatter cases landed with US2b and US4; `TodayHandlerSpec` adds calendar today at 1am.)* Add window tests at the handler level, one assertion each:
  - `ActivityQuerySpec`: `what` at 1am covers Fri 00:00 → now, including an entry at 00:30 Sat, and has `dayShown` Fri
  - reminders `AddHandlerSpec`: at 12:30am Sat, `tomorrow`, `saturday`, `nov 28` and `today` are all due Sat, Nov 28; `tomorrow`'s confirmation is `due Sat, Nov 28`
  - calendar `ListHandlerSpec`: `calendar today` at 1am shows Sat
  - `ActivityLogFormatterSpec`: the 1am empty message `Nothing recorded Fri, Nov 27.`

**Checkpoint**: US3 independently verifiable.

---

## Phase 7: User Story 4: nothing is created already overdue (P2)

**Goal**: every row of `contracts/refusals.md` and the FR-020a table. Nothing is written when a command is refused.
**Independent Test**: those rows on a pinned 4:02pm Sat clock (and 12:30am for the after-midnight row). On refusal, the store spy records no write.

- [X] T024 [US4] *(`ProposedDue` dropped the planned `typedDay` field: the message rules needed only `dayFromReminder`.)* Write `reminders-cli/Tests/RemindersLibTests/DueDateCheckSpec.swift`, then create `reminders-cli/Sources/RemindersLib/DueDateCheck.swift`:
  - `struct ProposedDue` and `checkDueNotPassed(_:clock:) throws` per data-model.md
  - a timed due has passed if `date <= now`; a date-only due has passed if its day is before `calendarToday` (FR-020)
  - messages exactly per `contracts/refusals.md`, with the typed time echoed as typed, the full date and time when `dayFromReminder`, and no current time
  - throws `ReminderHandlerError`
  - spec has one test per refusal row and one per accepted row- [X] T025 [US4] Update `reminders-cli/Sources/RemindersLib/AddHandler.swift`: resolve the date and call `checkDueNotPassed` **before** `store.fetchLists()` (R9). Update `AddHandlerSpec`: each `reminders add` row of `contracts/refusals.md` throws the message, and the spy store records no `fetchLists` and no `add`. `today` (date only) is accepted.
- [X] T026 [US4] Update `reminders-cli/Sources/RemindersLib/ChangeHandler.swift` and `ReminderChangeParsing.swift`:
  - the handler parses the date once and passes the `ParsedDate` into `parseReminderChanges` (no second `parseDate`, FR-023)
  - a time-only change merges onto the reminder's day (FR-020a); with no due date it uses today
  - the merged result goes through `checkDueNotPassed` before `store.update`
  - update `ChangeHandlerSpec` with every FR-020a row (update vs refusal; refused rows record no `update`)
  - update `ChangeCommandSpec` to the new `parseReminderChanges` signature and a pinned clock (its 2026-04 fixtures would now be refused)

**Checkpoint**: US4 independently verifiable.

---

## Phase 8: Polish and cross-cutting

- [X] T027 *(Done 2026-11-28 with US2. The search finds only `DateDisplay`, the log-file `yyyy-MM-dd` names, and ISO parsers.)* Delete `formatDate` (`Sources/GetClearKit/DateParser.swift`) and `formatRangeDescription` (`RangeParser.swift`) with their tests, and remove any remaining callers. Search every `Sources` tree for `DateFormatter()`, `dateFormat =` and `timeStyle`: every hit must be `DateDisplay`, a log file name, ISO, or a wire format (SC-005). Record the search in the commit message.
- [X] T028 [P] Add an `ARCHITECTURE.md` decision-log entry (2026-11-28, spec 019), placed beside the #211 entry: `Clock` + `Outlook` and why it's read once per command; the window as two "todays"; `DateDisplay` as the only formatter, friendly unless surprising; `ActivityQuery` closing #40's `what` half; reminders refusing passed due dates before any write; FR-022 reversing half of #211.
- [X] T029 [P] *(design.md "Dates" section added. The constitution is unchanged: "nothing created overdue" is a reminders rule, and its suite-wide part is already "No silent failures".)* Add a `design.md` "Dates" section (ethos, not mechanism): friendly words unless the date could surprise; one form everywhere; the night-owl window decided by common sense per phrase; nothing created overdue; the output says what it did, never why. Keep the constitution consistent: if a rule belongs there ("nothing is created overdue"), add it to `.specify/memory/constitution.md` too.
- [X] T030 *(Done 2026-11-28: 1,540 tests, lint at 14 warnings, down from 28. Lines: Clock, ActivityQuery, and ReminderFormatter 100%; DayPhrase, RangeParser, ReminderChangeParsing 99%+; DateDisplay 98.5%; ActivityLogFormatter 97.9%; DateParser 97.3%; MailFormatter 95.6%; DueDateCheck 94.4%. The only uncovered line left is `literalRange`'s `preconditionFailure`, unreachable unless a hard-coded literal stops parsing. Added tests for `timespan(from:)`, a lone number, and the calendar filter path.)* Run `./scripts/test` (0 failures) and `./scripts/lint` (clean, with no new warnings over the current 28). Run coverage per `project_coverage_tooling`, and report line, region, and function coverage for `Clock`, `DayPhrase`, `DateParser`, `RangeParser`, `DateDisplay`, `ActivityQuery`, `ActivityLogFormatter`, and `DueDateCheck`. Explain any uncovered line; don't just accept it.
- [X] T031 *(Done: `ParsedRange.searchEnd` keeps the range's last day apart from the look-back search bound, which fixed `what nov 20 to today` at 1am reading "– Nov 28". Also: one header rule on `ActivityResult`, no system-clock defaults below the handlers, one date parse in `change`, cached formatters, `leftPad` / `rightPad` in GetClearKit, a shared `resolveDay(orToday:)`, and the dead overload and wrappers removed. Skipped: renaming `name == nil` to an `isSurprising` field (naming only), a shared "pad to widest" helper (three different contexts), and a test-support target (no new targets).)* Run `/simplify` on the full branch diff, apply its findings, rerun the tests and lint.
- [X] T032 *(Done 2026-11-28 at 8:24pm: `get-clear what` with no range, `this week`, `last year`, `nov 20 to today`, and `banana`; `calendar week`, `list "dec 20 to jan 5"`, `next 3`. All read-only; output matches the contracts.)* Walk through `quickstart.md`'s read-only checks on a dev build (`.build/debug/*`), in daytime. No writes to real Reminders or Calendar.
- [X] T033 Update CLAUDE.md "Active Technologies" from "planned" to shipped, update the spec 019 status, and record the side finding (per-tool `what` showed every tool's activity) as fixed in the commit that landed T016.

---

## Dependencies and execution order

```text
Phase 1 ─▶ Phase 2 (T002 → T003 → T004 → T005 → T006 ; T007 after T002)
             │
             ├─▶ US1 (T008–T010)
             ├─▶ US2 (T011–T015)        [P] across tools
             ├─▶ US2b (T016 → T017 → T018/T019/T020)
             ├─▶ US3 (T021, T022 [P]; T023 after US2b's T016/T017)
             └─▶ US4 (T024 → T025, T026)
                         │
                         ▼
                 Phase 8 (T027 after US1, US2, US2b; T028–T033)
```

- **US1, US2, US2b and US4** depend only on Phase 2. US3's handler-level task (T023) also needs `ActivityQuery` (T016) and the formatter (T017).
- **Shared files:**
  - `ReminderFormatter.swift` is touched by T008 (US1) and T011 (US2): run T008 first.
  - `ReminderChangeParsing.swift` is touched by T009 (US1) and T026 (US4): run T009 first.
  - `ActivityLogFormatter.swift` is touched by T014 (US2) and T017 (US2b), `RecapFormatter.swift` by T015 (US2) and T019 (US2b), and calendar `ListHandler` / `ShowHandler` / `RemoveHandler` by T012 (US2) and T020 (US2b). The strategy runs US2b before US2, so the US2b task goes first, and the US2 task then moves the remaining formatting onto `DateDisplay`.
- **Commit rule:** each task's source and spec ship in one commit (review.md).

## Parallel opportunities

- Phase 2: T007 (`DateDisplay`) can run alongside T003–T005 once T002 lands.
- US2: T011 (reminders), T012 (calendar), T013 (mail) and T014 (GetClearKit time) touch different files.
- US2b: T018's five tool handlers are independent of each other once T016–T017 land.
- US3: T021 and T022 touch different specs.

## Implementation strategy

1. **MVP:** Phase 2 plus US1. Confirmations show what they resolved to, and that alone makes #211's rules safe.
2. **Then US2b:** messages, and the #40 consolidation. This is the most visible fix: no echoed text.
3. **Then US2:** consistency across lists and headers.
4. **Then US4:** refusals.
5. **Then US3:** the window. It last because it adds a new behavior on top of a display that can already show it (spec: "the window is only safe if its result is visible").
6. Each phase ends green and is pushed. The branch merges to `main` after Phase 8.
