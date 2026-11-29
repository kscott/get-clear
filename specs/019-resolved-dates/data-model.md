# Data Model: Spec 019

All types are pure values in GetClearKit unless noted (Foundation only; no framework imports).

## Clock — `Sources/GetClearKit/Clock.swift` (NEW)

The single reading of "now" for one command (FR-023), and the night-owl window (FR-009, FR-012).

```swift
public struct Clock: Sendable {
    public static let nightOwlEndHour = 2            // FR-012: the one named boundary
    public let now: Date
    public let calendar: Calendar                    // week start, time zone, locale

    public init(now: Date, calendar: Calendar)
    public static var system: Clock                  // Clock(now: Date(), calendar: .current)

    public var isInNightOwlWindow: Bool              // calendar.component(.hour, from: now) < nightOwlEndHour
    public var calendarToday: Date                   // startOfDay(now)
    public var dayYoureIn: Date                      // window ? calendarToday − 1 day : calendarToday
    public func today(for outlook: Outlook) -> Date  // .ahead → calendarToday, .back → dayYoureIn
}

public enum Outlook: Sendable { case ahead, back }   // creating + calendar views vs what/recap
```

Validation: `dayYoureIn` uses `calendar.date(byAdding: .day, value: -1, to:)`, never seconds (DST).

## DayReference — `Sources/GetClearKit/DayPhrase.swift` (UPDATE)

```swift
enum DayReference: Equatable {
    case fixed(Date)                  // explicit date with a year, ISO, US
    case yearless(month: Int, day: Int)
    case weekday(Int)
    case relative(Int)                // NEW: today 0, tomorrow +1, yesterday −1 — kept as a phrase
}

struct ResolvedDay: Equatable {       // NEW
    let date: Date                    // start of the resolved day (time attached later)
    let isSurprising: Bool            // FR-002: show the specific date, not a friendly word
}

extension DayReference {
    func resolve(_ clock: Clock, outlook: Outlook) -> ResolvedDay?          // R3 table
    func latestOccurrence(onOrBefore end: Date, clock: Clock) -> Date?       // range start (#209)
}
```

`isSurprising` is true when:
- `.fixed` or `.yearless`: it was typed as a date
- `.weekday`: it resolved 7 days out, or the window shifted it
- `.relative`: the window shifted it, for example `tomorrow` at 1am becomes the calendar day

`parseDayPhrase(_:cal:now:)` keeps its signature; `today` / `tomorrow` / `yesterday` now return `.relative`.

## ParsedDate — `Sources/GetClearKit/DateParser.swift` (UPDATE)

```swift
public struct ParsedDate {
    public let date: Date
    public let hasTime: Bool
    public let hasDate: Bool
    public let timeText: String?      // NEW: the time as typed ("3pm"), for FR-018 messages
    public let isSurprising: Bool     // NEW: from ResolvedDay; false for a bare time
}

public func parseDate(_ input: String, clock: Clock, outlook: Outlook = .ahead) -> ParsedDate?
```

The `now:` overload goes; every caller passes the command's clock.

## Span and ParsedRange — `Sources/GetClearKit/RangeParser.swift` (UPDATE)

```swift
struct Span: Equatable {              // NEW, internal
    enum Unit { case week, month, year }
    let unit: Unit
    let offset: Int                   // −1 last, 0 this, +1 next
    func resolve(_ clock: Clock, outlook: Outlook) -> (start: Date, end: Date)   // R4 table
}

public struct ParsedRange {
    public let start: Date
    public let end: Date              // R5: extended to now for a look-back range ending on dayYoureIn in the window
    public let isSingleDay: Bool
    public let friendly: String?      // NEW: "today", "Friday", "this week", "next month", "in the next 30 days";
                                      //      nil means show the specific dates (FR-002, FR-004)
}

public func parseRange(_ input: String, clock: Clock, outlook: Outlook) throws -> ParsedRange
public func parseRange(trailingArgs: [String], default: String, clock: Clock, outlook: Outlook) throws -> ParsedRange
```

Accepted spans: `week`, `month`, `year`, each with `this` / `next` / `last` (FR-009b adds `year`). `friendly` is nil when:
- the range was explicit (`X to Y`)
- a span or day was surprising (the window shifted it, or it moved a week or a year)
- the range crosses into another year

## DateDisplay — `Sources/GetClearKit/DateDisplay.swift` (NEW)

The only date and time formatter for people (FR-001, FR-003, SC-005).

```swift
public struct DateDisplay {
    public init(clock: Clock)
    public func day(_ date: Date, specific: Bool = false) -> String       // "today" / "Friday" / "Sat, Dec 5" / "Mon, Mar 15, 2027"
    public func dayAndTime(_ date: Date, hasTime: Bool, specific: Bool = false) -> String   // "… at 3:00 PM"
    public func time(_ date: Date) -> String                               // timeStyle .short, clock locale
    public func range(_ r: ParsedRange) -> String                          // r.friendly ?? "Nov 20 – Nov 28[, yyyy]"
    public func header(_ date: Date) -> String                             // day() with the first letter capitalized
}
```

Rules:

| Situation | Output |
|---|---|
| `specific == false` and the date is today, tomorrow, or yesterday | `today`, `tomorrow`, `yesterday` |
| `specific == false` and the date is 2–6 days ahead | the weekday name |
| anything else | `EEE, MMM d`, with `yyyy` added when the year differs from `calendarToday`'s |
| a specific range | no weekdays; the year once after the end if both ends share a non-current year, or on both ends if they differ (FR-004) |

## ActivityQuery — `Sources/GetClearKit/ActivityQuery.swift` (NEW, #40)

```swift
public struct ActivityResult {
    public let range: ParsedRange     // resolved with outlook .back
    public let entries: [ActivityLogEntry]
    public let dayShown: Date?        // single-day results: the day actually shown (after the FR-018 fallback)
    public let isCalendarToday: Bool  // no header (FR-007)
}

public enum ActivityQuery {
    public static func resolve(rangeText: String?, tool: String?, clock: Clock,
                               baseDirectory: URL? = nil) throws -> ActivityResult
}
```

It replaces the per-tool preambles (`isToday` string checks, `dateUsed = Date()`) and fixes `tool: nil` on the default range.

## DueDateCheck — `reminders-cli/Sources/RemindersLib/DueDateCheck.swift` (NEW)

```swift
struct ProposedDue {
    let date: Date                    // day, plus time if hasTime
    let hasTime: Bool
    let timeText: String?             // as typed
    let dayFromReminder: Bool         // FR-020a: time-only change kept the reminder's day
    let typedDay: Bool                // the person named a day
}

func checkDueNotPassed(_ due: ProposedDue, clock: Clock) throws   // throws ReminderHandlerError (FR-017/018/020a)
```

Passed means:
- with a time: `date <= clock.now`
- date only: the day is before `clock.calendarToday`

The message forms are in `contracts/refusals.md`.

## Relationships

```text
Clock ──▶ parseDayPhrase / DayReference.resolve ──▶ ResolvedDay ──▶ ParsedDate / ParsedRange
  │                                                                     │
  └──────────────▶ DateDisplay ◀────────────────────────────────────────┘
                       ▲
ActivityQuery ─────────┘   DueDateCheck (RemindersLib) uses Clock + DateDisplay for messages
```
