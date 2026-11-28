# Feature Specification: Dates Say What They Resolved To, Plus a Night-Owl Window

**Feature Branch**: `019-resolved-dates`
**Created**: 2026-11-28
**Status**: Draft
**Input**: User description: "Dates say what they resolved to, plus a night-owl window. (1) Every command that turns a date or range the user typed into an actual date shows the result in its confirmation or header, in one suite-wide form: weekday + month + day, plus the year whenever it isn't the current year. (2) Before 2am, relative day words — today, tomorrow, yesterday, weekday names, and dates without a year — count from the previous calendar day, because it's easier to lose track of time late at night than of the date. A bare time, a date with an explicit year, and an ISO date are not affected. The confirmation is what makes every such assumption safe, including the #211 rules."

---

## Background

Get Clear now makes deliberate assumptions about what a date means (#209, #211, released in 1.4.1):

- A weekday or a date with no year means **the next one after today, never today**. On a Tuesday, `tuesday` is a week out; on March 15, `march 15` is next year.
- In `X to Y`, the end resolves first and the start is the latest one on or before it. So `november 20 to november 28` said on Nov 28 is next year's.

Each rule is right on its own terms, but the output mostly hides what it decided. Verified against 1.4.1 on 2026-11-28:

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

### User Story 1 — Every resolved date is shown in full (Priority: P1)

When a command turns typed text into a date (a reminder's due date, an event's date), its confirmation shows that date in the suite's one form: weekday, month, and day, plus the year whenever it isn't the current year.

**Why this priority**: This is what makes the #211 rules safe. A date that moved to next week or next year must be visible as such.

**Independent Test**: On a known date, run `reminders add`, `reminders change`, and `calendar add` with a weekday, a yearless date that moves to next year, and an explicit date. Each confirmation shows the weekday, and shows the year exactly when it isn't the current year.

**Acceptance Scenarios** (today is Saturday, Nov 28, 2026):

1. **Given** the command `reminders add "Pay rent" friday`, **When** it runs, **Then** the confirmation includes `due Fri, Dec 4`.
2. **Given** the command `reminders add "Pay rent" november 28`, **When** it runs, **Then** the confirmation includes `due Sun, Nov 28, 2027`. The year is shown because the date isn't in 2026.
3. **Given** the command `calendar add "Dentist" march 15 2pm`, **When** it runs, **Then** the confirmation includes `Mon, Mar 15, 2027` and the time.
4. **Given** the command `reminders change "Pay rent" due tuesday`, **When** it runs, **Then** the confirmation includes `due → Tue, Dec 1`.
5. **Given** a date with a time (`reminders add "Call" tomorrow 3pm`), **When** it runs, **Then** the confirmation includes the date in the suite form and the time.

---

### User Story 2 — Every searched range says which dates it covered (Priority: P1)

When a command searches a range the person typed (`what`, `recap`, `calendar list`, and `calendar find`, `show`, `remove` with a range), its header or empty-result message states the dates it searched, in the suite form. It does not repeat the typed text.

**Why this priority**: A range that moved to next year searches the wrong dates without saying so. "Nothing recorded" is misleading when nothing was searched in the period the person meant.

**Independent Test**: On Nov 28, 2026, run `get-clear what "nov 20 to nov 28"` and `calendar list "nov 20 to nov 28"`. Both state `Nov 20 – Nov 28, 2027`.

**Acceptance Scenarios** (today is Saturday, Nov 28, 2026):

1. **Given** `get-clear what "nov 20 to nov 28"`, **When** nothing is recorded, **Then** the message names the range searched, `Sat, Nov 20 – Sun, Nov 28, 2027` (form per FR-004), not the typed words.
2. **Given** `calendar list "nov 20 to today"`, **When** it runs, **Then** the header or empty message names `Nov 20 – Nov 28` with no year, since both ends are in 2026.
3. **Given** `calendar list "december 20 to january 5"`, **When** it runs, **Then** the range shows both years (`Dec 20, 2026 – Jan 5, 2027`).
4. **Given** a single-day range (`get-clear what friday`), **When** it runs, **Then** the day is named in the suite form (`Fri, Dec 4`).
5. **Given** `what` or `recap` with no range (the default "today"), **When** it runs, **Then** it names the day it showed. This already happens for the "last active day" fallback (spec 001) and becomes the rule.

---

### User Story 3 — Just after midnight, "today" is still the day that just ended (Priority: P2)

Between midnight and 2am, each phrase gets the common-sense reading for what the person wants from it (FR-009 is the full table). At 12:30am on Saturday, `tomorrow` means Saturday. Looking at the day the person is still in (`reminders today`, `what`) means Friday, since its unfinished work is still real. Creating something "today", or with a bare time, means Saturday, since a Friday due date would be overdue at birth. `calendar today` and spans stay on Saturday, since Friday's events are over.

**Why this priority**: This is the new behavior. It depends on Stories 1 and 2: without the confirmation, the window would be a hidden cutoff, the kind #211 removed.

**Independent Test**: With the clock pinned to Saturday, Nov 28, 2026 at 12:30am, resolve each relative form and check it counts from Friday, Nov 27. Pin to 2:00am and check every form counts from Saturday.

**Acceptance Scenarios** (now is Saturday, Nov 28, 2026, 12:30am unless stated):

1. **Given** `reminders add "Call Bob" tomorrow`, **When** it runs, **Then** it is due Sat, Nov 28 and the confirmation says so.
2. **Given** `reminders add "Call Bob" today`, **When** it runs, **Then** it is due Sat, Nov 28. A Friday due date would be overdue at creation.
3. **Given** `reminders add "Call Bob" saturday`, **When** it runs, **Then** it is due Sat, Nov 28. Today counts as Friday, so the next Saturday after today is the one just begun.
4. **Given** `reminders add "Call Bob" november 28`, **When** it runs, **Then** it is due Sat, Nov 28, 2026. The next Nov 28 after Friday, Nov 27 is the one just begun.
5. **Given** `calendar today`, **When** it runs, **Then** it shows Saturday, Nov 28.6. **Given** `get-clear what` (no range) or `get-clear what today`, **When** it runs, **Then** it shows Friday, Nov 27's activity and names that day: the day the person is still in.
7. **Given** `reminders add "Call Bob" 3pm` (a bare time, meaning today at 3pm), **When** it runs, **Then** it is due Sat, Nov 28 at 3pm, following the creating-`today` row.8. **Given** `reminders add "Call Bob" 2026-11-28` or `november 28 2026`, **When** it runs, **Then** it is due Sat, Nov 28, 2026. Explicit dates are not affected.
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
5. **Given** `reminders add "Call Dave" today` (no time), **When** it runs, **Then** it's created due today. A date-only due today isn't overdue until the day ends, at any hour.6. **Given** `reminders add "Call Dave" 5pm`, **When** it runs, **Then** it's created due Sat, Nov 28 at 5pm.
7. **Given** `calendar add "Standup" today 9am`, **When** it runs, **Then** the event is created. A past calendar event is a legitimate record, so this rule is reminders-only.
8. **Given** now is 12:30am and `reminders add "Call Dave" today 12:15am`, **When** it runs, **Then** it's refused: `12:15am has already passed today. Use a later time, or "tomorrow 12:15am".`

---

### Edge Cases

- **Exactly 2:00:00am** counts as after the window (Story 3, scenario 8). The window is 00:00:00–01:59:59.
- **A range just after midnight**: `what monday to friday` at 1am Saturday counts from Friday. The end, `friday`, is the next Friday after Friday (Dec 4), and the start is the latest Monday on or before it (Nov 30). The header shows those dates.
- **A relative date with a time** (`tomorrow 9am` at 1am Saturday) is Sat, Nov 28 at 9am: the day word uses the window and the time is attached to that day.
- **`today` with a time inside the window** (`today 9pm` at 1am Saturday) is Sat, Nov 28 at 9pm. `today 1:30am` at 1am is half an hour away, so it's accepted.
- **`today` and `tomorrow` agree for two hours**: between midnight and 2am, both mean the calendar day that just began. `today` because it's an explicit reading, `tomorrow` because the window stops it skipping a day.
- **`yesterday` inside the window** looks back from the previous day (Thu, Nov 26 at 1am Saturday). It is the one word that points at a day that's over, because looking back is what it's for. That's useful for `what` and `recap`. As a reminder's due date it's refused (FR-017), like any past date.
- **Daylight-saving night**: the window is wall-clock 00:00–01:59 local. On a night when 2am is skipped or repeated, it ends when the local clock first reads 2:00.
- **Stored dates shown later** (`reminders list`, `calendar list` rows, `reminders show`) display dates that already exist; they are not resolved from typed text. They are out of scope for the format rule unless they share the code path (see Assumptions).
- **Claude-driven use**: Claude reads the confirmation like a person does. The suite form must be unambiguous enough that Claude can repeat it back ("I set it for Sat, Nov 28") without recomputing.

---

## Requirements *(mandatory)*

### Functional Requirements — The date form

- **FR-001**: The suite MUST have one form for showing a date it resolved from typed text: abbreviated weekday, abbreviated month, and day of month, plus the four-digit year whenever the date's year differs from the current year. Examples: `Sat, Nov 28`, `Mon, Mar 15, 2027`.
- **FR-002**: When a resolved date carries a time, the time MUST follow the date in the form the tools already use for times.
- **FR-003**: The form MUST be defined once, in shared suite infrastructure, and used by every command in FR-005 to FR-008. No tool may format resolved dates its own way.
- **FR-004**: A resolved range MUST be shown as `<start> – <end>` using FR-001's form for each end, except that when both ends are in the same year, the year is shown once, after the end, and only if it isn't the current year (`Nov 20 – Nov 28, 2027`). Whether each end carries its weekday in a range is settled in the plan, with the single-day form (FR-001) always carrying it. A range across two years shows both years.

### Functional Requirements — Where it's shown

- **FR-005**: `reminders add` and `reminders change` MUST show the resolved due date in FR-001's form in their confirmation.
- **FR-006**: `calendar add` MUST show the resolved start (and end, when given) in FR-001's form in its confirmation.
- **FR-007**: `what` (in every tool and in `get-clear`) and `get-clear recap` MUST name the range they searched in FR-001/FR-004's form, in every output: entries found, nothing recorded, and the last-active-day fallback. They MUST NOT echo the typed text in place of the resolved dates.
- **FR-008**: `calendar list`, and `calendar find` / `show` / `remove` when given a range, MUST name the range they searched in FR-001/FR-004's form in their empty-result message.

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
- **FR-011**: The window MUST be applied in one shared place, so due dates, events, and ranges agree. Because the table depends on the phrase and the command, the shared day grammar MUST let each caller say which reading it wants (look back at the day the person is in, or the calendar day), and the table above is the only source of which caller uses which.
- **FR-012**: The window boundary (2am) MUST be a single named value, not a literal repeated in code.
- **FR-013**: A new command that resolves a day (such as `reminders today`, when it lands) MUST be added to the FR-009 table, with its reading decided by the same test, before it ships.
- **FR-014**: The output MUST NOT explain why a date was chosen: no note about the window, next week, or next year. The full date (FR-001) is the whole confirmation; a surprising date is visible as itself. (Ken, 2026-11-28: the output says what it did, not its reasoning.)

### Functional Requirements — Nothing created overdue

- **FR-017**: `reminders add`, and `reminders change` when it sets a due date, MUST refuse a due date or time that has already passed at the moment the command runs. Nothing is created or changed, and the command exits non-zero with a one-line message.
- **FR-018**: The message MUST name what was given and suggest the fix, in one line, without stating the current time (that reads as nagging; Ken). Examples: `3pm has already passed today. Use a later time, or "tomorrow 3pm".` and `Sun, Nov 1 has already passed.` No other explanation, per FR-014.
- **FR-019**: A bare time means today at that time, with an unstated `today` (Ken). It MUST NOT roll forward to the next day; a passed time is refused (FR-017), not reinterpreted. When creating, it follows the creating-`today` row of FR-009, so `3pm` at 1am Saturday is Sat, Nov 28 at 3pm.
- **FR-020**: A date-only due date of today MUST be accepted at any hour; it isn't overdue until the day ends.
- **FR-021**: This rule MUST NOT apply to `calendar add`, where a past event is a legitimate record.

### Functional Requirements — Scope

- **FR-015**: No new commands, keywords, or flags. The window has no off switch in this feature; a config setting, if wanted, is a follow-up.
- **FR-016**: The #211 meanings are unchanged outside the window.

### Key Entities

- **Resolved date**: A day the suite worked out from typed text (with an optional time). Has one display form (FR-001).
- **Resolved range**: A start and end day worked out from typed text. Has one display form (FR-004).
- **Night-owl window**: The span of local wall-clock time (00:00–01:59) during which the typed day words `tomorrow`, `yesterday`, weekday names, and yearless dates count from the previous calendar day. `today` and bare times are outside it. One named boundary.

---

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every command in FR-005 to FR-008, the output alone tells a reader the exact date or dates the command used, with no ambiguity about the year. Verified by a table of commands run on pinned dates.
- **SC-002**: Zero outputs echo a typed range in place of the resolved dates.
- **SC-003**: Every relative form in FR-009 gives the previous-day answer at 00:00 and 01:59, and the normal answer at 02:00, verified with pinned clocks.
- **SC-004**: Every row of the FR-009 table gives its stated answer at 00:00 and 01:59 and the normal answer at 02:00, and every form in FR-010 gives the same answer inside and outside the window.
- **SC-006**: No reminder is ever created or changed to a due date or time that has already passed. Verified with pinned clocks across bare times, `today <time>`, `yesterday`, and explicit past dates, inside and outside the night-owl window.
- **SC-005**: One shared definition of the date form and one of the window boundary. A search of the tool Libs finds no other formatter used for resolved dates.

---

## Decisions locked (2026-11-28, with Ken)

- **Window ends at 2am**, not 4am. It should cover people still up and end well before early risers.
- **No explanatory note.** The output shows the date it chose and nothing about why. "I hate the note."
- **Common sense per phrase, not one rule.** "You are applying too much strictness on when to use common sense. The phrase using 'today' is important." The FR-009 table decides each phrase by what the person wants from it. Looking at the day you're in (`reminders today`, `what`) uses the previous day, because the explicit time can slip your mind and that day's unfinished work is still real. Creating "today" or with a bare time uses the calendar day, because nothing should be overdue at birth. `calendar today` and spans use the calendar day, because the events are over.
- **Spans get the same smarts at their turnover.** Week, month, and year (the latter new as a span) follow FR-009a: looking ahead gives the new unit, looking back gives the one you're still in, and `next` never skips a unit. The week's turnover follows the machine's first-day-of-week setting.
- **`reminders today` is decided now** (Friday at 1am Saturday). The command is coming, and its meaning has to make sense when it lands.
- **Views stay on the calendar date.** `calendar today`, spans, and the default `what` / `recap` range never shift, because showing nothing pending is never the common-sense reading.
- **Refusal messages don't state the current time.** "Adding the explicit time to the passed message feels like nagging."
- **Nothing is created overdue, and a passed time is refused, not guessed.** "A bare time doesn't feel the same as a bare date." `call dave 3pm` at 4pm creates nothing and says why, without being annoying about it. Reminders only; a past calendar event is legitimate.
- **"This week" at 1am Monday is the new week.** "This week" is forward-looking, so it follows the same rule as `calendar today`.

## Assumptions

- Month and weekday names follow the system locale, as the tools do today. The examples are en_US.
- "Current year" is the year of today's calendar date, not shifted by the window.
- The format rule covers dates resolved from typed text. Listing views that show stored dates keep their current formats, though the plan may move them onto the same formatter if they share the code.
- The activity log's "last active day" fallback (spec 001) already names the day it chose. This feature makes that the general rule and gives it the suite form.
- `calendar add`'s separate time reader (#212) is unchanged here; only its confirmation output is in scope.

## Out of Scope

- Changing which date a phrase means outside the window (settled in #211).
- A setting to turn the window off or move its boundary.
- The time-grammar unification, recurrence weekday table, and "is today" string checks (#212), except where FR-007 needs to know what range was searched.
- The `get-clear update` stale-check bug (#213).
