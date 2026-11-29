# Contract: Day Resolution

What every typed day phrase and span resolves to. These are the test fixtures for `DayPhraseSpec`, `DateParserSpec`, and `RangeParserSpec`. All clocks use the Gregorian calendar, `en_US`, America/Denver, with weeks starting Monday unless stated.

## Outside the window (Sat, Nov 28, 2026, 4pm)

| Text | `.ahead` | `.back` | Surprising |
|---|---|---|---|
| `today` | Sat, Nov 28 | Sat, Nov 28 | no |
| `tomorrow` | Sun, Nov 29 | Sun, Nov 29 | no |
| `yesterday` | Fri, Nov 27 | Fri, Nov 27 | no |
| `friday` / `next friday` / `on friday` | Fri, Dec 4 | Fri, Dec 4 | no |
| `saturday` | Sat, Dec 5 | Sat, Dec 5 | **yes** (7 days out) |
| `nov 28` | Sat, Nov 28, 2026 | same | yes (typed date) — **FR-022: today, not next year** |
| `nov 20` | Sat, Nov 20, 2027 | same | yes (typed date, next year) |
| `dec 4` | Fri, Dec 4, 2026 | same | yes (typed date) |
| `2026-11-01`, `nov 1 2026` | Sun, Nov 1, 2026 | same | yes |
| bare time `3pm` (DateParser) | Sat, Nov 28 at 3:00 PM | — | no |

| Range | Start – end | Friendly label |
|---|---|---|
| `nov 20 to nov 28` | Fri, Nov 20 – Sat, Nov 28, 2026 | none (explicit) |
| `monday to saturday` | Mon, Nov 30 – Sat, Dec 5 | none |
| `dec 20 to jan 5` | Sun, Dec 20, 2026 – Tue, Jan 5, 2027 | none |
| `this week` / `week` | Mon, Nov 23 – Sun, Nov 29 | `this week` |
| `next week` | Mon, Nov 30 – Sun, Dec 6 | `next week` |
| `last month` | Oct 1 – Oct 31 | `last month` |
| `this year` | Jan 1 – Dec 31, 2026 | `this year` |
| `7d` | Sat, Nov 28 – Fri, Dec 4 | `in the next 7 days` |

## Inside the window (Sat, Nov 28, 2026, 1:00am; `dayYoureIn` = Fri, Nov 27)

| Text | `.ahead` | `.back` | Surprising |
|---|---|---|---|
| `today` | Sat, Nov 28 | **Fri, Nov 27** | `.back`: yes |
| `tomorrow` | **Sat, Nov 28** | Sat, Nov 28 | yes |
| `yesterday` | **Thu, Nov 26** | Thu, Nov 26 | yes |
| `saturday` | **Sat, Nov 28** | Sat, Nov 28 | yes |
| `nov 28` | Sat, Nov 28, 2026 | same | yes |
| `nov 27` | Fri, Nov 27, 2026 | same | yes |
| bare time `3pm` | Sat, Nov 28 at 3:00 PM | — | no |
| `2026-11-28` | Sat, Nov 28, 2026 | same | yes |
| `7d` | Sat, Nov 28 – Fri, Dec 4 | same | no |
| default range (no text) for `what` / `recap` | — | Fri, Nov 27 00:00 → **now** (R5) | yes |
| `calendar today` (literal `today`, `.ahead`) | Sat, Nov 28 | — | no |

At exactly 2:00am, every row gets its outside-the-window answer counted from Saturday, so `tomorrow` = Sun, Nov 29.

## Turnover (FR-009a)

| Clock | Text | `.ahead` | `.back` |
|---|---|---|---|
| Mon, Nov 30, 1am (weeks start Monday) | `this week` | Nov 30 – Dec 6 | Nov 23 – Nov 29 (ends at now) |
| | `next week` | Nov 30 – Dec 6 | Nov 30 – Dec 6 |
| | `last week` | Nov 23 – Nov 29 | Nov 16 – Nov 22 |
| Tue, Dec 1, 1am | `this month` | December | November (ends at now) |
| | `next month` | December | December |
| | `last month` | November | October |
| Fri, Jan 1, 2027, 1am | `this year` | 2027 | 2026 (ends at now) |
| | `next year` | 2027 | 2027 |
| | `last year` | 2026 | 2025 |
| Sun, Nov 29, 1am (**weeks start Sunday**) | `this week` | Nov 29 – Dec 5 | Nov 22 – Nov 28 |
| Sun, Nov 29, 1am (weeks start Monday) | `this week` | Nov 23 – Nov 29 | Nov 23 – Nov 29 (no turnover) |

Turnover labels are not friendly: the window shifted them, so they show specific dates (FR-002).
