# Contract: Date Display

Exact output strings. Clock: Sat, Nov 28, 2026, 4pm, `en_US`, 12-hour, unless stated. In every 12-hour time below, the space before `AM` / `PM` is the system's narrow no-break space (U+202F), kept on purpose (Ken). FR-005 (confirmations) and FR-006 (empty results) in `spec.md` are part of this contract; the rows below add the lines the spec only describes.

## `DateDisplay` primitives

| Call | Output |
|---|---|
| `day(Nov 28)` | `today` |
| `day(Nov 29)` | `tomorrow` |
| `day(Nov 27)` | `yesterday` |
| `day(Dec 1)` | `Tuesday` |
| `day(Dec 4)` | `Friday` |
| `day(Dec 5)` | `Sat, Dec 5` (7 days out) |
| `day(Nov 25)` | `Wed, Nov 25` (past, not yesterday) |
| `day(Mar 15, 2027)` | `Mon, Mar 15, 2027` |
| `day(Dec 4, specific: true)` | `Fri, Dec 4` |
| `dayAndTime(Dec 4 15:00, hasTime: true)` | `Friday at 3:00 PM` |
| `dayAndTime(Dec 4 15:00, hasTime: true)`, `en_US@hours=h23` | `Friday at 15:00` |
| `header(Nov 28)` | `Today` |
| `header(Dec 1)` | `Tuesday` |
| `range(nov 20 to nov 28)` | `Nov 20 – Nov 28` |
| `range(nov 20 to nov 28)` resolved into 2027 | `Nov 20 – Nov 28, 2027` |
| `range(dec 20 to jan 5)` | `Dec 20, 2026 – Jan 5, 2027` |
| `range(this week)` | `this week` |
| `range(30d)` | `in the next 30 days` |

## Confirmations (in addition to FR-005)

| Command | Output |
|---|---|
| `reminders add "Call" friday` | `Added: Call (in Reminders) · due Friday` |
| `reminders add "Call" saturday priority high` | `Added: Call (in Reminders) · due Sat, Dec 5 · priority high` |
| `reminders add "Call" tomorrow 3pm` | `Added: Call (in Reminders) · due tomorrow at 3:00 PM` |
| `reminders change "Call" due tuesday` | `Updated "Call": due → Tuesday` |
| `calendar add "Dentist" friday 2pm` | `Added: Dentist · Friday at 2:00 PM – 3:00 PM (Work)` |
| `calendar add "Offsite" march 15` | `Added: Offsite · Mon, Mar 15, 2027, all day (Work)` |

## Stored dates

**`reminders list`** rows (Story 2):

```
Pay rent         ·  due today
Water bill       ·  due Sat, Dec 5 · repeating
Call Dave        ·  due Friday at 3:00 PM · high
Renew passport   ·  due Mon, Mar 15, 2027
```

**`reminders show`**: `Due:      Friday at 3:00 PM`, the same as the row.

**`calendar list "10d"`** day headers: `Today`, `Tomorrow`, `Wednesday`, `Sat, Dec 5`.

**`calendar show`**: `When:` uses `dayAndTime` for the start, and the end time follows `–`.

**`mail find`** result dates go through `DateDisplay.day` / `dayAndTime`, for example `yesterday at 4:12 PM` or `Wed, Nov 25`.

## `what` / `recap` headers (FR-007)

| Clock | Command | Header |
|---|---|---|
| 4pm Sat | `get-clear what` with entries | no header |
| 4pm Sat | `get-clear what yesterday` with entries | `Yesterday` |
| 4pm Sat | `get-clear what "nov 20 to nov 28"` | one header per day: `Fri, Nov 20` … `Today` |
| 1am Sat | `get-clear what` with entries | `Fri, Nov 27` |
| 4am Sat, FR-018 fallback to Friday | `get-clear what` | `Fri, Nov 27` |

Day headers in a multi-day `what` follow `header()`.
