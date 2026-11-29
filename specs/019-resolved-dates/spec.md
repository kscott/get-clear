# Feature Specification: Dates Say What They Resolved To, Plus a Night-Owl Window

**Feature Branch**: `019-resolved-dates`
**Created**: 2026-11-28
**Status**: Implemented (2026-11-28, branch `019-resolved-dates`)
**Input**: User description: "Dates say what they resolved to, plus a night-owl window. (1) Every command that turns a date or range the user typed into an actual date shows the result in its confirmation or header, in one suite-wide form: weekday + month + day, plus the year whenever it isn't the current year. (2) Before 2am, relative day words — today, tomorrow, yesterday, weekday names, and dates without a year — count from the previous calendar day, because it's easier to lose track of time late at night than of the date. A bare time, a date with an explicit year, and an ISO date are not affected. The confirmation is what makes every such assumption safe, including the #211 rules."

---

## Background

Get Clear now makes deliberate assumptions about what a date means (#209, #211, released in 1.4.1):

- A weekday or a date with no year means **the next one after today, never today**. On a Tuesday, `tuesday` is a week out; on March 15, `march 15` is next year.
- In `X to Y`, the end resolves first and the start is the latest one on or before it. So `november 20 to november 28` said on Nov 28 is next year's.

The weekday rule holds up. The yearless-date half doesn't: a date is a name you might be reading off something, and `call mom nov 28` on her birthday means today. This feature changes it (FR-022): during normal hours, a yearless date that is today means today. That also removes the range year jump, since `nov 20 to nov 28` on Nov 28 now ends today.

The output mostly hides what was decided. Verified against 1.4.1 on 2026-11-28:

| Command | Prints today | What's hidden |
|---|---|---|
| `reminders add "X" march 15` | `due Mar 15, 2027` | no weekday |
| `reminders change "X" due friday` | `due → Dec 4, 2026` | no weekday |
| `calendar add "X" march 15` | `Mon Mar 15` | **no year**: next year's date looks like this year's |
| `calendar list "nov 20 to nov 28"` | `No events — Nov 20 – Nov 28` | **no year**: shown only when a range spans two years |
| `get-clear what "nov 20 to nov 28"` | `Nothing recorded nov 20 to nov 28.` | **repeats the typed text**; never says which dates were searched |

The second part of this feature adds one more assumption, the **night-owl window**. Just after midnight, a person who hasn't gone to bed still thinks of the day that just ended as "today". At 12:30am on Saturday, they say `tomorrow` and mean Saturday, not Sunday. Ken's call (2026-11-28): time slips more easily than the date does late at night, so before 2am the relative day words count from the previous day. 2am, not 4am: the window should cover people who are still up and end well before early risers wake.

The two parts ship together because the window is only safe if its result is visible. A clear confirmation is what makes every one of these assumptions safe: the person (or Claude) sees the date that was chosen, right away, and can correct it.

---

## User Scenarios & Testing *(mandatory)*

The actors are the **person** typing commands at a terminal and **Claude** issuing commands on the person's behalf (design.md: two equal modes). Both must be able to see, in the output alone, which date a command chose.

### User Story 1 — Friendly by default, specific when the date could surprise (Priority: P1)

Output keeps the words a person would use (`today`, `Friday`, `this week`, `next week`) when the date is what anyone would assume. It switches to the specific date when the date could surprise: the night-owl window applied, the date moved to next week or next year, the person typed an explicit date, or a range crosses into another year (FR-002). "When the time is confusing, then we need specifics. Otherwise, be friendly." (Ken)

**Why this priority**: Specifics everywhere read like a log file and lose the plain-English register the suite is built on. Relative words everywhere hide exactly the moves (next week, next year, the window) that need to be seen.

**Independent Test**: On a pinned date, run each command in the FR-005 table. Every output matches its row.

**Acceptance Scenarios** (now is Saturday, Nov 28, 2026, 4pm, unless stated):

1. **Given** `reminders add "Call" friday`, **When** it runs, **Then** the confirmation says `due Friday`.
2. **Given** `reminders add "Call" saturday`, **When** it runs, **Then** the confirmation says `due Sat, Dec 5`, because the date moved to next week.
3. **Given** `reminders add "Call" march 15`, **When** it runs, **Then** the confirmation says `due Mon, Mar 15, 2027`, because it's next year.
4. **Given** `reminders add "Call" dec 4`, **When** it runs, **Then** the confirmation says `due Fri, Dec 4`, because the person typed a date.
5. **Given** `reminders add "Call" tomorrow 3pm`, **When** it runs, **Then** the confirmation says `due tomorrow at 3:00 PM`.
6. **Given** now is 12:30am Saturday and `reminders add "Call" tomorrow`, **When** it runs, **Then** the confirmation says `due Sat, Nov 28`, because the window applied.

---

### User Story 2 — One date form everywhere (Priority: P1)

Wherever the suite shows a date, it follows the same two rules: the friendly word when the date wouldn't surprise (Story 1), and otherwise one specific form, an abbreviated weekday, month, and day, plus the year when it isn't this year (`Sat, Nov 28`, `Mon, Mar 15, 2027`). That covers confirmations, empty-result messages, `what` and `recap` headers, `reminders list` and `show` rows, and calendar day headers. A date stored in Reminders and a date just typed look the same. In a list, the mix of friendly words and specific dates is the rule working: `Sat, Dec 5` next to `Friday` says the Saturday is next week.

**Why this priority**: Two forms for the same date (a confirmation saying `Sat, Nov 28` above a list row saying `Nov 28, 2026`) is the inconsistency this feature exists to remove (Ken: "make dates consistent").

**Independent Test**: Add a reminder, then list it and show it. The due date reads the same in all three.

**Acceptance Scenarios** (now is Saturday, Nov 28, 2026):

1. **Given** reminders due today, Fri, Dec 4 at 3pm, Sat, Dec 5, and Mon, Mar 15, 2027, **When** `reminders list` runs, **Then** the rows read:
   ```
   Pay rent         ·  due today
   Water bill       ·  due Sat, Dec 5 · repeating
   Call Dave        ·  due Friday at 3:00 PM · high
   Renew passport   ·  due Mon, Mar 15, 2027
   ```
2. **Given** the same reminders, **When** `reminders show` runs on each, **Then** its `Due:` line reads the same as its list row.
3. **Given** events today, tomorrow, Wednesday, and Sat, Dec 5, **When** `calendar list "10d"` runs, **Then** the day headers read `Today`, `Tomorrow`, `Wednesday`, `Sat, Dec 5`.
4. **Given** a range across years (`calendar list "dec 20 to jan 5"`), **When** it runs, **Then** it's shown as `Dec 20, 2026 – Jan 5, 2027`.
5. **Given** a Mac set to 24-hour time, **When** any of these show a time, **Then** it reads `at 15:00`.

---

### User Story 2b — Every empty result says what and when, in one order (Priority: P1)

Every empty-result message follows one pattern: what's missing, then when (FR-006). The "when" follows Story 1: friendly words unless the date could surprise. Nothing echoes the raw typed text. A search names what it searched for.

**Independent Test**: Run every row of the FR-006 table on a pinned clock; each output matches.

**Acceptance Scenarios**: the FR-006 table, row by row.

---

### User Story 3 — Just after midnight, each phrase gets the common-sense day (Priority: P2)

Between midnight and 2am, each phrase gets the common-sense reading for what the person wants from it (FR-009 is the full table). At 12:30am on Saturday, `tomorrow` means Saturday. Looking at the day the person is still in (`reminders today`, `what`) means Friday, since its unfinished work is still real. Creating something "today", or with a bare time, means Saturday, since a Friday due date would be overdue at birth. `calendar today` and spans stay on Saturday, since Friday's events are over.

**Why this priority**: This is the new behavior. It depends on Stories 1 and 2: without the confirmation, the window would be a hidden cutoff, the kind #211 removed.

**Independent Test**: With the clock pinned to Saturday, Nov 28, 2026 at 12:30am, resolve each row of the FR-009 table and check its stated answer. Pin to 2:00am and check every form gets its normal answer.

**Acceptance Scenarios** (now is Saturday, Nov 28, 2026, 12:30am unless stated):

1. **Given** `reminders add "Call Bob" tomorrow`, **When** it runs, **Then** it is due Sat, Nov 28 and the confirmation says so.
2. **Given** `reminders add "Call Bob" today`, **When** it runs, **Then** it is due Sat, Nov 28. A Friday due date would be overdue at creation.
3. **Given** `reminders add "Call Bob" saturday`, **When** it runs, **Then** it is due Sat, Nov 28. Today counts as Friday, so the next Saturday after today is the one just begun.
4. **Given** `reminders add "Call Bob" november 28`, **When** it runs, **Then** it is due Sat, Nov 28, 2026. The next Nov 28 after Friday, Nov 27 is the one just begun.
5. **Given** `calendar today`, **When** it runs, **Then** it shows Saturday, Nov 28.
6. **Given** `get-clear what` (no range) or `get-clear what today`, **When** it runs, **Then** it shows Friday, Nov 27's activity and names that day: the day the person is still in.
7. **Given** `reminders add "Call Bob" 3pm` (a bare time, meaning today at 3pm), **When** it runs, **Then** it is due Sat, Nov 28 at 3pm, following the creating-`today` row.
8. **Given** `reminders add "Call Bob" 2026-11-28` or `november 28 2026`, **When** it runs, **Then** it is due Sat, Nov 28, 2026. Explicit dates are not affected.
9. **Given** `get-clear what yesterday`, **When** it runs, **Then** it shows Thu, Nov 26, looking back from Friday night.
10. **Given** the same commands at exactly 2:00am, **When** they run, **Then** every form counts from Saturday, Nov 28 (`tomorrow` = Sun, Nov 29).
11. **Given** `reminders today` (planned command), **When** it runs, **Then** it shows the reminders due Fri, Nov 27, including the unfinished ones, and names that day.
12. **Given** now is 1am Monday, Nov 30 (weeks start Monday), **When** `calendar list "this week"` and `get-clear what "this week"` run, **Then** the calendar shows Nov 30 – Dec 6 and `what` shows Nov 23 – 29 (FR-009a).
13. **Given** now is 1am Friday, Jan 1, 2027, **When** `get-clear what "this year"` runs, **Then** it covers 2026.
14. **Given** a machine whose week starts on Sunday, at 1am Sunday, **When** `get-clear what "this week"` runs, **Then** it covers the week that ended Saturday. The turnover follows the setting.

---

### User Story 4 — Nothing is created already overdue (Priority: P2)

A reminder whose due date or time has already passed when it's created (or changed) is not saved. The tool says why in one line and suggests the fix. A bare time doesn't roll to tomorrow the way a bare date rolls forward: a date names a day, so there's always a next one, but a time is about today, and a time that's passed is a slip worth pointing out, not a guess to make.

**Why this priority**: Something overdue the moment it's created is never what the person meant. Before this feature, `reminders add "Call Dave" 3pm` at 4pm silently created an overdue reminder.

**Independent Test**: With the clock pinned to 4:02pm, run `reminders add "Call Dave" 3pm`. Nothing is created, and the message names the time and the fix. `reminders add "Call Dave" 5pm` succeeds.

**Acceptance Scenarios** (now is Saturday, Nov 28, 2026, 4:02pm):

1. **Given** `reminders add "Call Dave" 3pm`, **When** it runs, **Then** nothing is created and it fails with: `3pm has already passed today. Use a later time, or "tomorrow 3pm".`
2. **Given** `reminders add "Call Dave" today 3pm`, **When** it runs, **Then** the same refusal.
3. **Given** `reminders add "Call Dave" yesterday` or `reminders add "Call Dave" 2026-11-01`, **When** it runs, **Then** nothing is created and it fails, naming the date as already past.
4. **Given** `reminders change "Call Dave" due 3pm`, **When** it runs, **Then** the reminder is unchanged and the same refusal is shown.
5. **Given** `reminders add "Call Dave" today` (no time), **When** it runs, **Then** it's created due today. A date-only due today isn't overdue until the day ends, at any hour.
6. **Given** `reminders add "Call Dave" 5pm`, **When** it runs, **Then** it's created due Sat, Nov 28 at 5pm.
7. **Given** `calendar add "Standup" today 9am`, **When** it runs, **Then** the event is created. A past calendar event is a legitimate record, so this rule is reminders-only.
8. **Given** now is 12:30am and `reminders add "Call Dave" today 12:15am`, **When** it runs, **Then** it's refused: `12:15am has already passed today. Use a later time, or "tomorrow 12:15am".`

---

### Edge Cases

- **Exactly 2:00:00am** counts as after the window (Story 3, scenario 10). The window is 00:00:00–01:59:59.
- **A range just after midnight**: `what monday to friday` at 1am Saturday counts from Friday. The end, `friday`, is the next Friday after Friday (Dec 4), and the start is the latest Monday on or before it (Nov 30). The header shows those dates.
- **A relative date with a time** (`tomorrow 9am` at 1am Saturday) is Sat, Nov 28 at 9am: the day word uses the window and the time is attached to that day.
- **`today` with a time inside the window** (`today 9pm` at 1am Saturday) is Sat, Nov 28 at 9pm. `today 1:30am` at 1am is half an hour away, so it's accepted.
- **`today` and `tomorrow` agree for two hours**: between midnight and 2am, both mean the calendar day that just began. `today` because it's an explicit reading, `tomorrow` because the window stops it skipping a day.
- **`yesterday` inside the window** looks back from the previous day (Thu, Nov 26 at 1am Saturday). It is the one word that points at a day that's over, because looking back is what it's for. That's useful for `what` and `recap`. As a reminder's due date it's refused (FR-017), like any past date.
- **Daylight-saving nights**: the window is wall-clock 00:00–01:59 local. On the spring-forward night (2:00 becomes 3:00) it ends at 3:00. On the fall-back night (2:00 daylight becomes 1:00 standard, so 1:00–1:59 happens twice), it lasts three real hours and ends at the only 2:00. "The previous day" is counted in calendar days, never 24 hours of seconds.
- **A typed time in the repeated hour** (fall-back night) is left alone: `1:45am` means the first 1:45. At the second 1:30, that one has passed and is refused. Ken: "leave that night alone. it will be close enough."
- **Stored dates** (`reminders list`, `reminders show`, calendar rows and day headers) use the same form as resolved dates (FR-001). A date reads the same whether it was just typed or read from the store.
- **Claude-driven use**: Claude reads the confirmation like a person does. The suite form must be unambiguous enough that Claude can repeat it back ("I set it for Sat, Nov 28") without recomputing.

---

## Requirements *(mandatory)*

### Functional Requirements — The date form

- **FR-001**: Every specific date the suite shows, stored or just resolved, MUST use one form: abbreviated weekday, abbreviated month, and day of month, plus the four-digit year when it isn't the current year (`Sat, Nov 28`, `Mon, Mar 15, 2027`). A time follows as `at <time>`, in the Mac's 12- or 24-hour setting (`at 3:00 PM`, or `at 15:00`), the same way the week start follows the Mac's first-day-of-week setting. This replaces the suite's current six date formats and three time formats, including `reminders list` / `show` rows and calendar day headers.
- **FR-002**: Output MUST use the friendly relative word (`today`, `tomorrow`, `Friday`, `this week`, `next week`, `last week`, `in the next 30 days`) when the date is what anyone would assume. It MUST use the specific date (FR-001) when the date could surprise:
  - the night-owl window applied
  - a weekday moved to next week, or a yearless date moved to next year
  - the person typed an explicit date
  - a range crosses into another year
- **FR-003**: The form and the friendly-or-specific choice MUST each be defined once, in shared suite infrastructure. No tool may format dates its own way.
- **FR-004**: A range of specific dates MUST be shown as `<start> – <end>` without weekdays. The year is shown only when it isn't the current year: once, after the end, when both ends share it (`Nov 20 – Nov 28, 2027`), and on both ends when they differ (`Dec 20, 2026 – Jan 5, 2027`).

### Functional Requirements — What's shown

- **FR-005**: Confirmations MUST state the resolved date per FR-001/FR-002. At 4pm Saturday, Nov 28, 2026:

  | Command | Confirmation says |
  |---|---|
  | `reminders add "Call" friday` | `due Friday` |
  | `reminders add "Call" saturday` | `due Sat, Dec 5` (moved to next week) |
  | `reminders add "Call" march 15` | `due Mon, Mar 15, 2027` (next year) |
  | `reminders add "Call" dec 4` | `due Fri, Dec 4` (typed date) |
  | `reminders add "Call" tomorrow 3pm` | `due tomorrow at 3:00 PM` |
  | `reminders change "Call" due tuesday` | `due → Tuesday` |
  | `calendar add "Dentist" march 15 2pm` | `Mon, Mar 15, 2027 at 2:00 PM` |

- **FR-006**: Every empty-result message MUST read *what's missing, then when*, with no raw typed text. A search names what it searched for. At 4pm Saturday, Nov 28, 2026, unless noted:

  | Command | Message |
  |---|---|
  | `get-clear what` | `Nothing recorded so far today.` |
  | `get-clear what` at 1am Sat | `Nothing recorded Fri, Nov 27.` |
  | `get-clear what "nov 20 to nov 28"` | `Nothing recorded Nov 20 – Nov 28.` |
  | `calendar what friday` | `Nothing recorded in calendar Friday.` |
  | `calendar what saturday` (next week) | `Nothing recorded in calendar Sat, Dec 5.` |
  | `get-clear recap` | `Quiet so far. Ready for the next thing.` |
  | `get-clear recap "last week"` | `Nothing recorded last week.` |
  | `calendar today` | `No events today.` |
  | `calendar week` | `No events this week.` |
  | `calendar list "nov 20 to nov 28"` | `No events Nov 20 – Nov 28.` |
  | `calendar list "dec 20 to jan 5"` | `No events Dec 20, 2026 – Jan 5, 2027.` |
  | `calendar find dentist "next week"` | `No events matching 'dentist' next week.` |
  | `calendar show Planning friday` | `No event matching 'Planning' Friday.` |
  | `calendar show Planning` (default 30 days) | `No event matching 'Planning' in the next 30 days.` |

- **FR-007**: `what` (every tool and `get-clear`) and `get-clear recap` headers MUST follow FR-001/FR-002 when they show entries. A single day that is today has no header, as now. Any other day, including the window's Friday at 1am and the last-active-day fallback, is headed with the friendly word or the specific date per FR-002.
- **FR-008**: `calendar show` and `remove` searches are by event title. Their miss messages MUST say so (`No event matching 'X' …`), the same way `find` does, so an event title isn't mistaken for a calendar name.

### Functional Requirements — The night-owl window

The window is judged per phrase, by what the person wants from it, not derived from one rule (Ken, 2026-11-28: "you are applying too much strictness on when to use common sense"). The test for each row: does the answer leave the person with something real, something still pending or worth looking at, rather than something already over or overdue at creation?

- **FR-009**: Between 00:00:00 and 01:59:59 local time, each phrase MUST resolve as in this table (example: 1am Saturday, Nov 28, 2026):

  | Phrase | Resolves to | Why |
  |---|---|---|
  | `tomorrow`, a weekday name (with or without `next` / `this`), a date without a year | counted from the previous day: `tomorrow` = **Sat**, `saturday` = **Sat**, `nov 28` = **Sat, Nov 28, 2026** | stops the word skipping a day the person hasn't slept through yet |
  | `yesterday` | **Thu, Nov 26** | looking back from Friday night |
  | `reminders today` (planned command, decided now so it makes sense when it lands) | **Fri, Nov 27** | Friday's unfinished reminders are still pending, and they're what someone up late is looking at |
  | `what` / `recap` with no range, or `what today` | **Fri, Nov 27** | looking back over the day the person is still in |
  | `calendar today` | **Sat, Nov 28** | Friday's events are all over; showing them would be nothing pending |
  | `today` when creating (`reminders add "X" today`, `calendar add "X" today`) | **Sat, Nov 28** | a Friday due date would be overdue at creation, which is never what was meant |
  | a bare time when creating (`reminders add "X" 3pm`) | **Sat, Nov 28 at 3pm** | carries an unstated `today` (FR-019), so it follows the row above |
  | spans (`this` / `next` / `last` + `week` / `month` / `year`, `calendar week`) | see FR-009a | the window matters only at the moment the unit turns over |
  | `7d` and other N-day windows | **the calendar date** | they count forward from now |

- **FR-009a**: A span (`week`, `month`, `year`, with `this` / `next` / `last`) changes under the window only when the previous day falls in a different unit, which is just after midnight at the turn of a week, month, or year. The week's turnover follows the machine's first-day-of-week setting (Monday on Ken's Mac; Saturday night into Sunday for a Sunday-start setting); nothing is hard-coded. At the turnover:

  | You type | Looking ahead (`calendar`, a future `reminders week`) | Looking back (`what`, `recap`) |
  |---|---|---|
  | `this <unit>` | **the new unit**; the one that ended has nothing pending | **the unit just ending**, the one you're still in and would review |
  | `next <unit>` | **the new unit**; the next one would skip a unit, the same slip as `tomorrow` | the new unit |
  | `last <unit>` | **the unit just ending** | **the one before it** |

  Examples. At 1am Monday, Nov 30, 2026, `calendar list "this week"` is Nov 30 – Dec 6 and `what this week` is Nov 23 – 29. At 1am Dec 1, `calendar list "next month"` is December and `what last month` is October. At 1am Jan 1, 2027, `what this year` is 2026 and `calendar list "this year"` is 2027.
- **FR-009b**: `year` becomes a span alongside `week` and `month`: `year`, `this year`, `next year`, `last year`. Ranges accept it in every command that takes a range.

- **FR-010**: The window MUST NOT change a date with an explicit year, or an ISO or US date with a year.
- **FR-011**: The window MUST be applied in one shared place, so due dates, events, and ranges agree. Because the table depends on the phrase and the command, the shared day grammar MUST let each caller say which reading it wants (look back at the day the person is in, or the calendar day; the `Outlook` in the plan), and the table above is the only source of which caller uses which.
- **FR-012**: The window boundary (2am) MUST be a single named value, not a literal repeated in code.
- **FR-013**: A new command that resolves a day (such as `reminders today`, when it lands) MUST be added to the FR-009 table, with its reading decided by the same test, before it ships.
- **FR-014**: The output MUST NOT explain why a date was chosen: no note about the window, next week, or next year. The full date (FR-001) is the whole confirmation; a surprising date is visible as itself. (Ken, 2026-11-28: the output says what it did, not its reasoning.)

### Functional Requirements — Nothing created overdue

- **FR-017**: `reminders add`, and `reminders change` when it sets a due date, MUST refuse a due date or time that has already passed at the moment the command runs. Nothing is created or changed, and the command exits non-zero with a one-line message.
- **FR-018**: The message MUST name what was given, in one line, without stating the current time (that reads as nagging; Ken). For a passed time it also suggests the fix (a later time, or tomorrow). For a past date, the date alone is the message. Examples: `3pm has already passed today. Use a later time, or "tomorrow 3pm".` and `Sun, Nov 1 has already passed.` No other explanation, per FR-014.
- **FR-019**: A bare time means today at that time, with an unstated `today` (Ken). It MUST NOT roll forward to the next day; a passed time is refused (FR-017), not reinterpreted. When creating, it follows the creating-`today` row of FR-009, so `3pm` at 1am Saturday is Sat, Nov 28 at 3pm.
- **FR-020**: A date-only due date of today MUST be accepted at any hour; it isn't overdue until the day ends.
- **FR-020a**: `reminders change "X" due <time>` with only a time MUST keep the reminder's existing day and replace its time; with no existing due date, the day is today. The result is then checked like any other (FR-017): if it has already passed, nothing changes. This includes a reminder that was already overdue, since changing only its time would leave it overdue (Ken, 2026-11-28). At 4pm Saturday, Nov 28, 2026:

  | Reminder before | `change "Call Dave" …` | Result |
  |---|---|---|
  | due Fri, Dec 4 (no time) | `due 3pm` | `Updated "Call Dave": due → Friday at 3:00 PM` |
  | due Fri, Dec 4 at 10am | `due 3pm` | `Updated "Call Dave": due → Friday at 3:00 PM` |
  | due today at 5pm | `due 3pm` | refused: `3pm has already passed today. Use a later time, or "tomorrow 3pm".` |
  | due today at 5pm | `due 6pm` | `Updated "Call Dave": due → today at 6:00 PM` |
  | overdue, due Thu, Nov 26 | `due 3pm` | refused: `Thu, Nov 26 at 3:00 PM has already passed. Give a day too, like "due friday 3pm".` |
  | no due date | `due 3pm` | refused: `3pm has already passed today. Use a later time, or "tomorrow 3pm".` |
  | no due date | `due 6pm` | `Updated "Call Dave": due → today at 6:00 PM` |

  When the day came from the reminder rather than from what was typed, the refusal names the full date and time, since "today" would be wrong.
- **FR-021**: This rule MUST NOT apply to `calendar add`, where a past event is a legitimate record.

### Functional Requirements — Yearless dates and the clock

- **FR-022**: Outside the night-owl window, a yearless date that is today MUST mean today, not next year (this reverses that half of #211). `call mom nov 28` on Nov 28 is due today; `nov 20 to nov 28` on Nov 28 ends today. A yearless date already past this year still means next year. Weekday names keep the #211 rule: `saturday` on a Saturday is next week, and `monday to saturday` said on a Saturday is Mon, Nov 30 – Sat, Dec 5.
- **FR-023**: Each command MUST read the clock once, at the start, and use that one reading for every date it resolves, checks, and shows. The clock (now and calendar) is passed in, so tests can pin it; no command calls the system clock again mid-way.

### Functional Requirements — Scope

- **FR-015**: No new commands or flags. The only new vocabulary is the `year` spans (FR-009b). The window has no off switch in this feature; a config setting, if wanted, is a follow-up.
- **FR-016**: Outside the window, the #211 meanings are unchanged except for FR-022.

### Key Entities

- **Resolved date**: A day the suite worked out from typed text (with an optional time). Has one display form (FR-001).
- **Resolved range**: A start and end day worked out from typed text. Has one display form (FR-004).
- **Night-owl window**: The span of local wall-clock time (00:00–01:59) during which each phrase resolves per the FR-009 table: some count from the previous calendar day, others stay on the calendar date. One named boundary.

---

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every row of the FR-005 and FR-006 tables produces exactly its stated output on a pinned clock. Wherever a date could surprise (FR-002), the output alone tells a reader the exact date, with no ambiguity about the year.
- **SC-002**: Zero outputs echo a typed range in place of the resolved dates.
- **SC-003**: Every row of the FR-009 and FR-009a tables gives its stated answer at 00:00 and 01:59 and the normal answer at 02:00, and every form in FR-010 gives the same answer inside and outside the window. Verified with pinned clocks, including a Sunday-start week.
- **SC-004**: No reminder is ever created or changed to a due date or time that has already passed. Verified with pinned clocks across bare times, `today <time>`, `yesterday`, explicit past dates, and the FR-020a table, inside and outside the night-owl window.
- **SC-005**: One shared definition of the date form, one of the friendly-or-specific choice, and one of the window boundary. A search of the tool Libs finds no other date formatter.

---

## Decisions locked (2026-11-28, with Ken)

- **Window ends at 2am**, not 4am. It should cover people still up and end well before early risers.
- **No explanatory note.** The output shows the date it chose and nothing about why. "I hate the note."
- **Common sense per phrase, not one rule.** "You are applying too much strictness on when to use common sense. The phrase using 'today' is important." The FR-009 table decides each phrase by what the person wants from it. Looking at the day you're in (`reminders today`, `what`) uses the previous day, because the explicit time can slip your mind and that day's unfinished work is still real. Creating "today" or with a bare time uses the calendar day, because nothing should be overdue at birth. `calendar today` and spans use the calendar day, because the events are over.
- **Friendly by default, specific when the date could surprise.** "We're losing all relative date statements — that feels like a loss that isn't desired. When the time is confusing, then we need specifics. Otherwise, be friendly." (FR-002)
- **One date form everywhere, stored or resolved.** "Make dates consistent." (FR-001) Lists and day headers use the friendly words too (Option A, with examples).
- **Times follow the Mac's 12- or 24-hour setting** (`at 3:00 PM` on Ken's Mac), like the week start follows its first-day-of-week setting.
- **Empty messages: what's missing, then when**, in one order across every command (FR-006).
- **A yearless date that is today means today** during normal hours (FR-022). "The yearless date is more properly assumed to be current." Weekday names keep next-week; `monday to saturday` on a Saturday "starts in 2 days and extends."
- **The clock is read once per command and passed in** (FR-023).
- **`change … due <time>` keeps the reminder's day and refuses a passed result, including on an already-overdue reminder** (FR-020a, decided row by row with Ken).
- **Spans get the same smarts at their turnover.** Week, month, and year (the latter new as a span) follow FR-009a: looking ahead gives the new unit, looking back gives the one you're still in, and `next` never skips a unit. The week's turnover follows the machine's first-day-of-week setting.
- **`reminders today` is decided now** (Friday at 1am Saturday). The command is coming, and its meaning has to make sense when it lands.
- **Calendar views and forward-looking spans stay on the calendar date.** `calendar today` and `calendar week` never shift, because showing nothing pending is never the common-sense reading. `what` / `recap` look back, so their default range shows the day you're in (FR-009).
- **Refusal messages don't state the current time.** "Adding the explicit time to the passed message feels like nagging."
- **Nothing is created overdue, and a passed time is refused, not guessed.** "A bare time doesn't feel the same as a bare date." `call dave 3pm` at 4pm creates nothing and says why, without being annoying about it. Reminders only; a past calendar event is legitimate.
- **"This week" at 1am Monday:** looking ahead (calendar), it's the new week, following the same rule as `calendar today`. Looking back (`what this week`), it's the week you're still in (FR-009a).

## Assumptions

- Month and weekday names follow the system locale, as the tools do today. The examples are en_US.
- "Current year" is the year of today's calendar date, not shifted by the window.
- The one date form covers every date the suite shows, stored or resolved (Ken: "make dates consistent").
- The activity log's "last active day" fallback (spec 001) already names the day it chose. This feature makes that the general rule and gives it the suite form.
- `calendar add`'s separate time reader (#212) is unchanged here; only its confirmation output is in scope.

## Out of Scope

- Changing which date a phrase means outside the window, beyond FR-022 (a yearless date that is today means today). Everything else stays as settled in #211.
- A setting to turn the window off or move its boundary.
- The time-grammar unification, recurrence weekday table, and "is today" string checks (#212), except where FR-007 needs to know what range was searched.
- The `get-clear update` stale-check bug (#213).
