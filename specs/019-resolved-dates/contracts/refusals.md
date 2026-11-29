# Contract: Refusals (FR-017 to FR-021)

A refused command writes nothing and exits non-zero, with one line on stderr through `fail()` (prefix `Error: `). The current time is never stated (FR-018).

| Clock | Command | Message |
|---|---|---|
| Sat 4:02pm | `reminders add "Call Dave" 3pm` | `3pm has already passed today. Use a later time, or "tomorrow 3pm".` |
| Sat 4:02pm | `reminders add "Call Dave" today 3pm` | same |
| Sat 4:02pm | `reminders add "Call Dave" 3:30pm` | `3:30pm has already passed today. Use a later time, or "tomorrow 3:30pm".` |
| Sat 4:02pm | `reminders add "Call Dave" yesterday` | `Fri, Nov 27 has already passed.` |
| Sat 4:02pm | `reminders add "Call Dave" 2026-11-01` | `Sun, Nov 1 has already passed.` |
| Sat 4:02pm | `reminders add "Call Dave" nov 27 3pm` | `Fri, Nov 27 at 3:00 PM has already passed.` |
| Sat 12:30am | `reminders add "Call Dave" today 12:15am` | `12:15am has already passed today. Use a later time, or "tomorrow 12:15am".` |
| Sat 4:02pm | `change` on a reminder due today 5pm, `due 3pm` | `3pm has already passed today. Use a later time, or "tomorrow 3pm".` |
| Sat 4:02pm | `change` on an overdue reminder (Thu, Nov 26), `due 3pm` | `Thu, Nov 26 at 3:00 PM has already passed. Give a day too, like "due friday 3pm".` |
| Sat 4:02pm | `change` on a reminder with no due date, `due 3pm` | `3pm has already passed today. Use a later time, or "tomorrow 3pm".` |
| Sat 4:02pm | `change "Call Dave" due yesterday` | `Fri, Nov 27 has already passed.` |

The typed time is echoed as typed (`3pm`, `3:30pm`, `12:15am`), not reformatted, because it's what the person wrote. `today 3pm` produces the same message as `3pm`, since a bare time carries an unstated `today` (FR-019).

**Accepted, not refused:**
- `reminders add "X" today` at any hour (date only, FR-020)
- `reminders add "X" 5pm` at 4:02pm
- `calendar add "Standup" today 9am` at 4pm (FR-021)
- `change` on a reminder due Fri, Dec 4 with `due 3pm`, which becomes Fri, Dec 4 at 3:00 PM (FR-020a)

**Order (R9):**
- `add` resolves and checks before any store call.
- `change` checks after `store.resolve` (it needs the reminder's day) and before `store.update`.
