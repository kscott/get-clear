# Get Clear — Architecture

**Update this document when:** a structural decision is made or a significant pattern is established. GitHub issues are the source of truth for work to be done — nothing task-like belongs here.

---

## Current structure

### Layer model

Every tool has three package targets. The split is structural, not conventional — the Swift package graph enforces it. A Lib target that doesn't declare a framework dependency cannot accidentally import one.

**`*Lib`** — all domain logic. Pure Swift, no system framework imports. Handler functions take protocol types, return `String`, and throw domain errors. Value types, parsing, formatting, lookup decisions, and validation all live here. The rule: if it's a decision — which record to update, how to interpret input, whether a field is valid, what the output should say — it belongs in Lib.

The canonical handler signature: `func handle*(args: ParsedArgs, store: any *Store) throws -> String`. No framework types in the parameter list. No side effects beyond what the store protocol permits. Return value is the output string printed by the CLI.

**Framework boundary** (`*EventKit`, `*Messages`, `*JMAP`, etc.) — imports the system framework and implements the Lib protocol. Its job is type conversion and field assignment. A line of code at the boundary should read like `field = value`, not like a decision. A conditional at the boundary is a signal that logic has leaked from Lib. Pure assignment needs no tests — the field names say what they do.

**Auditing for boundary leakage:** `grep -rn "private func" <boundary-dirs>` surfaces every candidate. The filter: if the function's signature contains no framework types (`EK*`, `CN*`, `JMAP*`, etc.), it has no reason to be at the boundary — it's a pure function that belongs in Lib where it can be tested. Functions whose signatures are entirely `String → String` or `String → Bool` are the clearest offenders.

**`*CLI` / `main.swift`** — requests permissions, constructs the concrete store, dispatches to handler functions, prints output. 30–40 lines. No logic beyond dispatch.

**`GetClearKit`** — shared infrastructure with no tool-specific knowledge. Check here before writing anything suite-wide — if it's not tool-specific, it probably belongs here or already exists. What's in it: `Command` enum + `runCLI` (version/help/unknown dispatch), `parseArgs`/`ParsedArgs` (argument parsing), `parseRange`/`ParsedRange` (date and range parsing), `ValueChange<T>` (suite-wide change type), `ANSI` (colour output), `ActivityLog` (logging sent items), `UpdateChecker` (version check on launch).

**`AppleEventKitSupport`** — shared CoreGraphics utilities used by boundary targets that import EventKit. Cannot live in GetClearKit because GetClearKit is pure Foundation and cannot import CoreGraphics. Does not import EventKit itself — only CoreGraphics. The rule for adding here: the function must be framework-adjacent (operating on CoreGraphics or similar types) but contain no EventKit or business logic. Currently: `rgbComponents(from: CGColor?)` and `hexColor(from: CGColor?)`.

### The backend substitution test

A new backend (Gmail, Google Calendar) must be implementable by creating a new boundary target — without changing any handler, formatter, Lib function, or shared type.

If adding a backend requires changing handler signatures, error types, result types, or resolution logic, the shared protocols are not right yet. The test: could you swap `AppleReminderStore` for a hypothetical `GoogleTasksStore` and have every handler in RemindersLib work unchanged? If not, find what's wrong with the abstraction and fix it before the second backend lands.

This is the principle behind the pre-#61 foundation issues. `HandlerContext` (#174), `SendAddress` (#167), and `HandlerError` (#168) are not cleanup — they are the condition under which Gmail is a new implementation of an existing protocol rather than a new set of patterns. The same applies to `NamedCollection` (#171) before Google Calendar (#55): `GoogleCalendarStore` should return `[NamedCollection]` for the same reason `AppleCalendarStore` does.

A backend that is hard to add is a signal that something in Lib owns a decision it should not own, or that a shared type has not been named yet.

### Making code testable

Everything in `*Lib` should be tested — not just handlers, but parsers, formatters, value types, lookup functions, and any logic with a branch. If it lives in Lib and isn't covered, that's a gap to close, not a known limitation to accept.

Handler functions take a protocol (`any *Store`), not a concrete framework type. Tests inject a spy. No permissions, no framework state — just domain types in, strings out.

The active discipline is to pull code toward Lib, not to accept what ended up in CLI. If logic is sitting in `main.swift` or at the boundary because it was convenient to write there, the question is what refactor moves it into Lib where it can be tested.

When code seems untestable, find the design that makes it testable:

- **Extract pure functions.** Parsing, validation, formatting, and lookup are pure functions. They don't need a store or a framework — pull them out and spec them directly.
- **Identify missing value types.** A function that's hard to test is often doing too many things. Name what it's computing, give it a clear initializer, and the caller becomes a thin coordinator over testable pieces.
- **Watch for data clumps** (Fowler). When the same group of parameters appears together across multiple functions, they're usually a domain concept that hasn't been named yet. The tell: if you removed one item from the group, the others would stop making sense together. The pattern may span more than one method — that's often how you spot it. Extract a struct, name the concept, and it becomes explicit, documentable, and constructable in tests.
- **Inject I/O as closures.** Interactive flows that call `readLine()` or write files should take those operations as closure parameters — the function stays pure and testable, the CLI or factory layer provides the real implementation.
- **Separate the decision from the side effect.** If logic and I/O are entangled, pull the decision out first (what to write, what message to show), then let something else act on it. The decision is testable; the act doesn't need to be.

The threshold: if exercising a branch requires a permission dialog or a file to exist on disk, the code is in the wrong layer.

**Suite type naming.** Suite types are plain, unprefixed `<Thing>Tests` (e.g. `AddHandlerTests`), scoped to their test module. Identically-named suites in different targets (`RemindersLibTests.AddHandlerTests`, `ContactsLibTests.AddHandlerTests`) do not collide — they are module-scoped Swift types, not ObjC-runtime-registered classes. Filenames stay `*Spec.swift`, one per source file.

---

## Decision log

### 2026-11-28 — Dates say what they resolved to; the night-owl window; nothing created overdue (spec 019)

**Decision:** every command reads one `Clock` (GetClearKit: `now` + `calendar`) at the start and passes it to everything that resolves, checks, or shows a date. Handlers take `clock: Clock = .system`; only tests build a pinned one, so the constitution's "timestamps come from the system clock" holds. The calendar carries the Mac's first-day-of-week and 12/24-hour settings.

**The night-owl window** (00:00–01:59, `Clock.nightOwlEndHour`) is two "todays": `calendarToday` and `dayYoureIn`, the previous day inside the window. Callers say which they want with an `Outlook`: `.ahead` (creating, calendar views) or `.back` (`what`, `recap`).
- `DayReference` gains `.relative` so `today` / `tomorrow` / `yesterday` survive parsing until the outlook is known.
- Weekdays and yearless dates count from `dayYoureIn`.
- Spans are data (`Span`: week / month / year × last / this / next). `next` always counts from `dayYoureIn`, so it never skips a unit.
- A look-back range ending on `dayYoureIn` runs on to `now`, so activity after midnight is still the same night.
- The per-phrase table in spec 019 FR-009 / FR-009a is the source of which phrase reads which way; it was decided case by case with Ken, not derived from one rule.

**A yearless date that is today means today** outside the window (FR-022), reversing that half of #211. Weekday names keep next-week.

**`DateDisplay` is the only date and time formatter for people.** It shows a friendly word (`today`, `Friday`, `this week`) unless the date could surprise, and the specific `Sat, Dec 5[, 2027]` form otherwise. "Could surprise" is decided where the date is resolved (`ResolvedDay.isSurprising`, `ParsedRange.name == nil`), not in the formatter, because only resolution knows the phrase. Times use the short style, so a 24-hour Mac reads `15:00`; the system's narrow no-break space before AM/PM is kept (Ken). It replaced `formatDate`, `formatRangeDescription`, calendar's six module formatters, the activity log's header and `h:mma` times, `TimespanFormatter`'s time, and mail's display dates. Its formatters are all built in `init` and never changed after, so one display is safe to share across threads; a cache filled on first use raced under parallel tests.

**One reader for each piece of a date (#212).** `DayPhrase` reads days and `WeekdayNames` holds the weekday names (recurrence parsing used to keep its own copy). `timeMentions(in:)` (`TimeOfDay.swift`) finds every time in a string, 12-hour with am/pm or 24-hour with a colon. DateParser and calendar's `EventDateTime` both use it, so `calendar add … friday 14:30` is a timed event, as it already was in `reminders add`.

**`ActivityQuery`** is the one `what` / `recap` preamble (#40's `what` half): it resolves looking back, reads the log (tool-filtered on every path, fixing per-tool `what` showing all tools on the default range), and reports the day shown. No output echoes typed text; empty results read "what's missing, then when".

**Reminders never saves something already overdue** (`DueDateCheck`, RemindersLib). `add` checks before any store call; `change` parses the date once, merges a time onto the reminder's day, and checks before `update`. Messages say what was given and, for a time, the fix, but never the current time. `calendar add` is exempt: a past event is a real record.

**Noticed, not acted on:** test targets can't share a file without a new package target, so `testCalendar` / `pinnedClock` are copied into each target's `Fixtures.swift` (GetClearKit, reminders, calendar). The fall-back night's repeated hour is left alone (Ken: "close enough").

### 2026-11-28 — One date grammar: the next one after today, never today (#211)

**Decision:** `DayPhrase.swift` is the only place in the suite that reads a day: `parseDayPhrase` turns text into a `DayReference` (`.fixed` / `.yearless` / `.weekday`), and the reference resolves itself with `nextOccurrence(after:)` or `latestOccurrence(onOrBefore:)`. `parseDate` (due dates) adds only the time; `parseRange` / `parseSingleDate` (what to show) add only spans and "X to Y". Every form works in both: `yesterday` in due dates, a leading `on` in ranges.

**The rule (Ken's call):** a weekday or a date with no year always means the next one after today, never today itself. Whoever means today says `today`. On a Tuesday, `tuesday` and `next tuesday` are both a week out; `next` adds emphasis, not a week. On March 15, `march 15` is next year at any hour, which replaces DateParser's old 9am cutoff. A range's end follows the same rule, so `november 20 to november 28` said on Nov 28 is next year's; through today is `november 20 to today`. A range's start is still the latest one on or before the end (#209), so `tuesday to friday` said on a Tuesday starts today.

**Why:** the two parsers disagreed. On a Tuesday, `tuesday` was next week as a due date and today as a range, and a yearless date flipped to next year at 9am when setting but at midnight when looking. The person typing knows what today is, so a name that could mean today should mean the next one.

### 2026-11-28 — Explicit ranges resolve the end first; parseRange throws (#209)

**Decision:** In `"X to Y"`, the end resolves as a lone date would (next occurrence, today included). A start written without a year (`march 15`, `3/15`) or as a bare weekday then takes the latest occurrence on or before that end, so `november 2 to november 4` stays in one year, `december 20 to january 5` crosses the new year, and `monday to friday` said on a Wednesday covers this Monday through this Friday (Ken's call: the input is ambiguous, and the week you're in is the likeliest reading). A start with its own year, or `today`/`yesterday`/`tomorrow`, keeps its date. A range that still ends before it starts throws `RangeParseError.endsBeforeStart`. The private `DateReference` enum (`.fixed` / `.yearless` / `.weekday`) carries the difference until the end is known.

**Why:** Each side used to roll forward on its own, so a range that began in the recent past came out backwards (Nov 2, 2027 → Nov 4, 2026) and every tool showed an empty list with no error.

**`parseRange` throws instead of returning nil.** A nil couldn't say *why*, and "unrecognised range" is the wrong message for a range that parsed but runs backwards. Seven callers each had their own guard and message for the nil case; they now just `try`, and every tool prints the parser's message. As a side effect, `text what` no longer prints its range error to stdout with exit 0.

**Ranges read dates the way `DateParser` does:** the two parsers shared their month and weekday tables and date readers (now all private to `DayPhrase.swift`, see #211), which brought abbreviated months (`nov 2`), month-day-year (`november 2 2026`) and US dates (`3/10/2027`, formerly misread as year 3) to ranges. The two parsers are still separate grammars with different rollover rules (DateParser compares against now, RangeParser against the start of today; on today's weekday, DateParser means next week and RangeParser means today). Unifying them means settling those meanings, so that's left for a later issue. (Done the same day in #211, above.)

`calendar-cli/Tests/CalendarLibTests/RangeParserSpec.swift` was deleted: it tested GetClearKit's parser from CalendarLib (no matching source file) and was a strict subset of `GetClearKitTests/RangeParserSpec.swift`.

### 2026-11-23 — Get Clear.app owns the privacy identity; self-update (#210, spec 018)

**Decision:** The suite ships as one signed, notarized `Get Clear.app`. Its main executable (`GetClearApp` target) is a launchd agent registered with `SMAppService`; the six commands live in `Contents/Helpers/`, on PATH as `/usr/local/bin` links. Inside the app, every Reminders / Calendars / Contacts / Messages call goes to the helper over XPC; a development build (no app around it) keeps direct, terminal-attributed access. Full rationale and spike results: `specs/018-app-bundle-identity/research.md`.

**Why:** macOS charges a permission request to the *responsible process*. Run from a terminal, that's the terminal, so under a terminal with no privacy usage strings (Tecolot) every request was silently denied with no prompt and nothing to enable. A launchd agent is responsible for itself, and with `SMAppService` the containing app is the identity (verified on 27.2.1: `launchctl procinfo`, prompts, and Privacy & Security all say Get Clear).

**Wire format:** one `@objc perform(Data) -> Data` method that never changes. Everything inside is plain `Codable` values: `HelperEnvelope` / `HelperReply` / `HelperFailure` and `HelperGate` (GetClearKit), and per tool a `*HelperRequest` enum (one case per store method), a `Remote*Store`, and a `dispatch*Request` function (each Lib). Encoding and error mapping exist once, in `HelperCaller` / `HelperResponder`. A tool's own store error travels typed, so handlers' `catch let e as ReminderStoreError` still match. Any other error travels as its exact text (stdout and stderr unchanged). Adding a store method means adding one enum case, one remote method, and one dispatch case.

**Boundaries:** XPC lives in `HelperXPC`; `SMAppService` and the permission requests live in `GetClearApp`; `Security` (`SecStaticCode`) lives in `get-clear`'s `SelfUpdater`. GetClearKit stays Foundation-only. `makeReminderStore` and `makeCalendarStore` moved into `ReminderStoreFactory` / `CalendarStoreFactory` library targets (like `ContactStoreFactory`) so `get-clear recap` / `setup` use them; that dropped `get-clear`'s last EventKit use and gave recap its first spec (`RecapSelection`). Part of #203.

**Self-update:** each release publishes `get-clear.pkg` and `Get-Clear.zip` (the notarized app). `get-clear update` downloads the zip beside the app, verifies identifier + team + notarized with `SecStaticCodeCheckValidity`, swaps with `renamex_np(RENAME_SWAP)`, and restarts the helper. It falls back to the PKG when the app isn't writable. Grants survive because the designated requirement doesn't change. The installed version is the app's `CFBundleShortVersionString`, not the PKG receipt. Postinstall gives the app to the user so the swap needs no password.

**Build:** `scripts/build-app` (assemble + sign inside-out; the commands keep their 1.3.x signing identifiers, e.g. `mail-bin`, so mail's Keychain item doesn't prompt) and `scripts/build-pkg` (payload, non-relocatable app) are shared by CI and local builds. `scripts/build-icon` renders `assets/GetClear.svg`.

**Noticed, not acted on:**
- **Fixed 2026-11-28; it was never a flake.** On the Command Line Tools, `scripts/test` builds failed with "plugin for module 'TestingMacros' not found" whenever many targets rebuilt, and passed after enough reruns. Cause: SwiftPM passes `-plugin-path …/host/plugins/testing` to some test targets' compiles and not others, depending on build order. A target compiled without it can't load the macros, and reruns got through only because finished targets were cached. `scripts/test` now passes the path to every compile. Retrying a failure that is "known" hid this for two specs, and it also hid real compile errors behind the same retry.
- Releases 1.3.2–1.3.5 were bumped by editing `VERSION` alone, so `--version` still reported Get Clear 1.3.1. Bump only with `scripts/bump-version`.

### 2026-11-23 — PKG is the only install method; curl installer removed (#46)

**Decision:** `install.sh` is deleted. The signed, notarized PKG is the only supported way to install Get Clear. CLAUDE.md, going-live.md, and spec 005's status now say so; specs 002 and 007 still mention the curl installer as history and are not rewritten.

**Why:** Decided in April (#46; going-live.md, `30ede99`: "PKG is the only install path for the target audience") but never carried out, so the script and the docs describing it stayed. They kept leading Claude to treat curl as a live path, most recently drafting it into spec 018 as a supported installer. The script was also already wrong: `release.yml` publishes only `get-clear.pkg`, while `install.sh` downloaded from the archived per-tool repos (`kscott/<tool>-cli/releases/latest`), so at best it installed stale pre-monorepo binaries.

**Kept, contrary to #46's original text:** `scripts/uninstall`. The PKG ships it as `/usr/local/share/get-clear/uninstall.sh` (spec 005 FR-008, README), and it already handles only the PKG layout. #29 (uninstall: add curl install path) is closed as won't do.

### 2026-09-04 — get-clear adopts the argument-shape rule (#202)

**Decision:** The sixth binary — `get-clear` itself (`Sources/GetClear/`), never covered by any Phase 2 issue — now goes through `parseCommand` via a new `GetClearCommandShapes.swift`. `recap` gets the same bare-range shape as calendar's `list`/`today`/`week`; `setup`/`update`/`check-update` get the same zero-argument stray-token guard the other five tools' no-arg commands already have, via a shared `validateNoArguments(_:shape:)` helper. `what` is deliberately untouched — consolidating it is #197's job, not this issue's.

**New `GetClearTests` target** — `get-clear` never had one before. `@testable import GetClear` works fine for an executable target under SwiftPM 6.0. Only the one new file this issue added (`GetClearCommandShapes.swift`) has direct tests; the rest of `Sources/GetClear/` shows 0% coverage, same as it did before this issue (just newly visible) — `get-clear` never went through the business-logic-extraction project the five tools got (#35-39), so its handlers mix EventKit/network/interactive-I/O directly with no injectable seam. Filed as **#203**, explicitly out of scope here — a project on the scale of #35-39, not a quick fix.

**Handlers converted from `async` (calling `fail()`/`exit()` inline) to `async throws`**, matching the confirmed suite-wide convention: handlers throw, only the CLI entry point (`main.swift`) calls `fail()`. Verified by grep that `fail(` appears only in each tool's `main.swift` — every actual handler throws its domain error instead. Introduced `GetClearError` (a plain struct + `LocalizedError`, matching contacts/text/mail's shape rather than reminders'/calendar's older `CustomStringConvertible`/no-conformance shapes) as the wrapError target and the type every remaining `fail()` call in `RecapCommand.swift`/`UpdateCommand.swift` now throws instead.

**Drive-by lint fixes** (Ken's explicit request, same discipline as #193/#195/#194): 2 `force_unwrapping` (a `Calendar.date(byAdding:)` converted to a graceful fallback since it fails only in practically-impossible overflow cases; a malformed-URL-from-GitHub case converted to a loud `throw` since that's a real, user-visible failure mode) and 1 `cyclomatic_complexity` in `RecapFormatter.swift`'s `formatRecap`, fixed by extracting `formatMultiDayRecap`/`dayGroups` — two genuinely separate responsibilities (which days exist vs. what belongs to a given day) that were tangled in one function. Also fixed a real (non-SwiftLint) compiler warning: `main.swift`'s `default: usage()` discarded `usage()`'s return value, meaning an unrecognized-for-get-clear command printed nothing at all — now `print(usage())`.

**Discovered along the way, filed as follow-ups, not fixed here:** error types have drifted into three incompatible shapes across the six binaries (plain struct, `CustomStringConvertible`, `LocalizedError`) — **#204** proposes unifying on `LocalizedError` (the Foundation-standard shape, already used by 4 of 6 tools, and the one that needs the least code since `main.swift`'s explicit typed catches become unnecessary once a type conforms).

**Coverage:** `Sources/GetClear/` — one new fully-tested file (`GetClearCommandShapes.swift`, `GetClearError.swift`), rest at the same 0% it always was (see #203). Suite: 1282/1282 tests passing, lint 29 warnings (down from 32 — zero left in `Sources/GetClear/`).

### 2026-09-04 — Mail adopts the argument-shape rule; `--draft` retired (#194, spec 015 Phase 2)

**Decision:** Mail's four dispatched commands (`send`, `draft`, `find`, `open`) go through `parseCommand` via `MailCommandShapes.swift`. `draft` is a new top-level command — `mail draft "<to>" ... body "<text>"` — sharing `send`'s exact shape (`MailCommandShapes.draft = .send`) and composition logic (`SendHandler.swift`'s private `compose(...)`); only the final action (`client.send` vs `client.saveDraft`) and confirmation wording differ. `--draft` is deleted. This closes design.md's one open flag violation ("`--draft` in mail is the current open violation... The fix is `mail draft`") — not a new decision, just finally implementing one already on record, done now because rewriting this exact parser was the natural moment.

**GetClearKit gains `Keyword(repeatable:)` and `ParsedCommand.repeatedValues`:** mail's `cc` and `attach` can each be given more than once in one command (`cc bob cc carol`, `attach a.pdf attach b.pdf`) — both real, tested, intentional behavior predating this issue. Confirmed with Ken this is a genuinely different situation from contacts' `change` ([[feedback-change-parsing-stays-separate]]): `cc`/`attach` repeats are the *same kind of value* at higher cardinality (a string, one per occurrence), not a different value shape needing operation semantics (add/remove/replace/clear). That distinction is why this got a shared parser extension where contacts' case did not — extending the model one dimension (cardinality) is not the same move as bolting on a different model (operations). A `Keyword` opts in with `repeatable: true`; `parseCommand` then appends to `ParsedCommand.repeatedValues[canonical]` instead of throwing `duplicateKeyword` on the second occurrence. Additive — every existing shape and every existing `ParsedCommand` construction is unaffected (`repeatedValues` defaults to `[:]`).

**Also discovered mid-issue:** `to`'s and `cc`'s "send to multiple people" already works today, but only via a Contacts **group** name expanding to every member (`resolveRecipients`'s group-lookup branch) — not via ad-hoc multiple names/emails in one command. That ad-hoc case is #68 (deferred, unrelated to this issue) — Ken confirmed he works around it with groups today, which is exactly the mechanism this issue leaves untouched.

**`body`'s required-and-non-empty check moved from a hand-rolled guard into the shared parser**, via `CommandShape.requiresTrailingText` (added in #195 anticipating exactly this — mail's `body` was the second occurrence, text's `message` the first). `SendHandler.swift` no longer has its own `guard !bodyText.isEmpty` — `parseCommand` throws `ArgumentError.missingValue(keyword: "body")` itself before the handler's business logic ever runs.

**Two lint issues introduced then fixed within this same change** (caught by `./scripts/lint` before commit, per the discipline the #193/#195 sessions established): the private `compose(...)` helper hit `function_parameter_count` (6 params) — fixed by dropping the redundant `shape` parameter, since `.draft` and `.send` are definitionally the same value; and `loadGroupMembers`'s `for` loop with a single `if` inside — pre-existing, copied verbatim during the rewrite rather than actually fixed as planned — converted to `for ... where`.

**Coverage:** MailLib was already at 99.5%/98.5%/98.1% (lines/regions/functions) before this issue — the highest baseline of any tool in Phase 2. Landed at 99.5%/97.8%/96.7%; the small dip is new surface (`composeMessage`, `MailError.badArguments`), both covered except one confirmed compiler-artifact closure (same category as #193's ContactsLib findings — verified real vs. artifact by checking the underlying line actually executes).

### 2026-09-04 — Contacts adopts the argument-shape rule (#193, spec 015 Phase 2)

**Decision:** Contacts' seven dispatched commands (`add`, `find`, `show`, `remove`, `list`, `rename`, `lists`, `open`) go through `parseCommand` via `ContactCommandShapes.swift` — every identifier is a single quoted token, every keyword value is single-token and single-occurrence, unrecognized tokens error. `change` is the one exception: it does not route through the shared parser at all. Its email/phone fields are multi-value `ValueChange<String>` (a contact can hold several of each), needing a two-token replace form (`email OLD NEW`) and an `add`/`remove` prefix that a one-token-per-keyword parser can't express — a real semantic difference from every single-value keyword elsewhere in the suite, not an accident of implementation. `parseContactChanges` (`ContactChangeParsing.swift`) keeps its own tokenizer but now reuses GetClearKit's `ArgumentError` cases (`unknownKeyword`, `missingValue`, `duplicateKeyword`) for the errors it does share, instead of inventing its own wording — every previously-silent `default: i += 1` skip (an unrecognized token, a keyword missing its value, `add company` naming an unsupported field) is now one of these.

**Behavior changes, confirmed with Ken before implementing:**
- `add`'s `email`/`phone` are now single-occurrence — a second `email` keyword is a `duplicateKeyword` error instead of silently appending a second address. Usage text only ever showed one each; multiple emails at creation time is now `add` once, then `change "<name>" add email <second>`.
- `change`'s `company` value is now a single quoted token (`company "Acme Corp"`), matching every other keyword's value in the suite, instead of free-joining unquoted tokens until the next keyword.
- `add "<name>" to "<group>"` combined with `email`/`phone`/`company` in the same call is now a hard error naming the conflict — `to` assumes an existing contact, the other keywords create one, and combining them was previously just silently ignored (only `to` was ever looked at).

**Why no shape for `change`:** Declaring `email`/`phone`/`company`/`add`/`remove` as `Keyword`s in a `CommandShape` would make `parseCommand` cap each value at one token and error on the second occurrence of a field name — exactly the behavior `change` needs to *not* have. Rather than force multi-value semantics through a parser built for single-value fields, `ContactCommandShapes.swift` documents the omission and `ChangeHandler.swift` extracts the name identifier manually (`args[1]`, already exactly one token, satisfying FR-001 without help from the shared parser).

**`lists` and `open` gained the same zero-argument stray-token guard** reminders' got in #201 and calendar's got in #192 — main.swift wires `args` into `handleLists` and `handleOpen` (`handleOpen` didn't receive them before). `what` stays untouched, same precedent as calendar.

### 2026-09-02 — Calendar adopts the argument-shape rule (#192, spec 015 Phase 2)

**Decision:** Calendar's eight dispatched commands (`add`, `find`, `show`, `remove`, `list`, `next`, `calendars`, `setup`, `open`; `today`/`week` too) now go through the shared `parseCommand`, via `CalendarCommandShapes.swift`. Calendar has no keyword fields at all yet (no `add`/`change` equivalent of `priority`/`repeat`/`url`) — every shape is just an identifier (or none) plus an optional `.bareDateRange` trailing phrase, so this migration is purely a strictness tightening, not a redesign. `today`, `week`, `calendars`, `setup`, and `open` gained the same zero-argument stray-token guard reminders' `lists`/`open` got in #201 — none of them received the `args` array before this. `what` stays untouched, matching spec 015 Phase 1's precedent (mid-migration under #40/#197, suite-wide not tool-specific).

**Why:** `find`'s query/range split was genuinely ambiguous — it guessed whether trailing tokens were part of the query or a range, trying `parseRange` on different token spans until one worked, silently absorbing an unparseable range into the query as a last resort. `show`/`remove`'s optional range had the same silent-fallback hole in reverse: an unparseable range string fell back to the default 30-day window instead of erroring. `next`'s count (`Int(args[1]) ?? 5`) silently defaulted to 5 on any non-numeric input. All three are now `CalendarHandlerError`s naming the bad value (FR-024), and `find`'s query is a plain one-token identifier — quoted if multi-word — same rule as everywhere else, no more guessing.

**`bareDate` renamed to `bareDateRange`** (same day, discovered starting this issue) — see the entry below.

**`handleDefault` removed.** `ListHandler.swift` had a bare range shorthand (`calendar 7d` working without the `list` command word) that was live before the #140 three-tier migration (April 2026) — `main.swift`'s old `default:` case called it — but the migration's dispatch rewrite dropped the wiring while carrying the function and its tests forward untouched, so it had been dead code (defined, unit-tested, unreachable) for months with zero reports. Deleted rather than restored: it worked by guessing whether an unrecognized first token happened to parse as a range, the exact silent-inference pattern this issue (and spec 015 generally) removes everywhere else — reviving it would have reintroduced ambiguous dispatch into the one tool this issue just made explicit. It was also never documented (no README/usage-text mention) and had no equivalent in any other tool. `reminders <unrecognized-token>` already takes the same path calendar now takes uniformly: shared `runCLI` prints usage and exits 0.

calFilter resolution (`calendar work today`) is a separate, pre-existing subsystem — parsed before `parseCommand` ever sees the args — and untouched by this issue.

### 2026-09-02 — Shared command-argument parser (spec 015)

**Decision:** One argument parser for the whole suite — `parseCommand(_:shape:)` in `Sources/GetClearKit/CommandArguments.swift` — driven by a per-command `CommandShape` descriptor (`identifiers`, `leading` region, `keywords`, `trailingTextKeyword`). It replaces reminders' join-everything-then-regex-split `parseOptions`, which silently dropped a bare multi-word list name and treated `due` as filler instead of a keyword. Every identifier is exactly one token, quoted if it has a space — no "greedy up to the first keyword" — with a keyword's value following the same one-token rule, except `due`/`date`, which stays free-form multi-token since it's the same field as the bare date, just introduced explicitly (FR-013). `list` is now a required keyword on every reminders command that names a target list, not a bare positional. Phase 1 wires all eight of reminders' argument-taking commands (`add`, `change`, `rename`, `remove`, `done`, `show`, `list`, `find`); Phase 2 (#192 calendar, #193 contacts, #194 mail, #195 text) wires the rest.

**Why:** The old parser had two live "no silent failures" holes: a bare multi-word list name that didn't match an existing calendar silently became part of the date string, and `change "X" priority high due none` dropped the `due none` clear because `due` was stripped as filler ahead of whatever keyword happened to come first. FR-024 also closed three more: an unrecognized `priority` value, an unknown `list … by` sort key, and an unparseable date on `add`/`change` all used to drop or default silently; they now error, matching how recurrence already behaved.

**A key implementation nuance:** a keyword's value is capped at one token (not greedy) specifically so `ArgumentError.unknownKeyword` is reachable at all — under a fully generic "collect until the next recognized keyword" reading, a stray unrecognized token would always get silently absorbed into whatever value or bareDateRange region preceded it, and the case would be unreachable code. `due`/`date` is the sole exception because it's semantically the same field as the bare date/range, which is itself free-form.

**2026-09-02, same day — renamed `bareDate` to `bareDateRange`.** Discovered while starting #192 (calendar): the field was never date-specific in behavior, only in its first consumer (reminders). Calendar needs the identical mechanism for a bare range (`calendar find dentist next week`). Renamed `LeadingRegion.bareDate` → `.bareDateRange` and `ParsedCommand.bareDate` → `bareDateRange` before a second tool could build on the misleading name — purely an internal Swift symbol, never user-visible (confirmed: no error message or usage text references it).

**Deferred:** `lists` / `open` take no arguments and don't currently receive the args array (`.open` dispatches before the command switch), so a stray-token guard for them needs plumbing outside this feature's scope — **#201**.

### 2026-09-01 — Test framework: Swift Testing (spec 016)

**Decision:** The suite moved from Quick + Nimble to Swift Testing. `describe`/`context` → nested `@Suite` structs; `it` → `@Test`; Nimble matchers → `#expect` / `#require`. Filenames stay `*Spec.swift`, one per source file. 1,073 `it` blocks → 1,073 `@Test`, zero consolidations.

**Why:** Quick's `QuickSpec` subclasses `XCTestCase`, so every test transitively linked XCTest — which ships only with a full Xcode install, not the Command Line Tools. A CLT update in mid-2026 stopped bundling XCTest and `swift test` broke on every machine without Xcode; CI (Xcode-equipped runners) kept passing and masked it.

**This is the second round trip.** Before 2026-04-11 (`99a20f6`) the tests were a hand-rolled `TestRunner` harness that existed specifically to avoid the XCTest/Xcode dependency. Adopting Quick + Nimble traded it back. Swift Testing — toolchain-bundled, no XCTest — solves it properly: the suite now builds and runs on CLT-only and on Linux.

**Toolchain:** `swift-tools-version` 5.9 → 6.0 (Swift Testing's SwiftPM integration needs it); language mode stays v5 via package-level `swiftLanguageModes: [.v5]`. The five vestigial `*-cli/Package.swift` (+ `.resolved`, + dead `.github/` workflows) were deleted at the same time. One production line changed: `ReminderChangeError` gained `Equatable` to match its three sibling error types.

**CLT tooling:** SwiftPM 6.x on the Command Line Tools does not wire up the bundled `Testing.framework` (passes `-I` where it needs `-F`; the test binary's rpath misses `Testing.framework` and `lib_TestingInterop.dylib`). `scripts/test` adds the `-F` / `-rpath` flags; devs and hooks call it instead of bare `swift test`. CI (full Xcode) is unaffected and `ci.yml` stays `swift test`.

### 2026-04-10 — Command enum and runCLI added to GetClearKit

**Decision:** All command name strings are defined once in `GetClearKit/Commands.swift` as a `Command` enum. Each tool declares a private `Cmd` subset enum whose `init?` maps suite commands to tool-local cases. `runCLI` owns version/help/empty/unknown dispatch.

**Why:** Five tools each maintained their own string literals for command names. Any rename or addition required changes in multiple places with no compile-time safety. The `sms`→`text` rename was missed in the installer HTML for exactly this reason.

**What it revealed:** The `knownCommands` set in calendar-cli duplicated flag detection that belongs in GetClearKit. Fixed in the same session (commit 591d269).

### 2026-04-10 — Monorepo migration decided

**Decision:** Migrate all six repos into `get-clear` as a monorepo before public launch.

**Why:** GetClearKit changes require push + `swift package update` in each tool repo. Cross-cutting refactors span six repos. Issue history is split. The Command enum refactor made the friction tangible — every GetClearKit change is a two-repo operation.

**Plan:** git filter-repo for history import; gh issue transfer for open issues; API recreation with backlinks for closed issues; archive tool repos. Full plan in #34.

### 2026-04-27 — ValueChange<T> adopted as suite-wide change type (#141)

**Decision:** `ValueChange<T>` (cases: `.unchanged`, `.cleared`, `.added(T)`, `.removed(T)`, `.replaced(from: T, to: T)`) lives in `GetClearKit` and is the standard change type for all tool change structs. Parser and handler code enforce cardinality at the boundary — single-value fields only ever produce `.cleared` or `.replaced`; the type permits more than any field uses.

**Why:** Contacts introduced the need to distinguish multi-value fields (email, phone) from single-value fields (company) in the same change struct. Two types with no shared structure drift independently as cases are added. One type with parser-enforced cardinality eliminates that risk. Suite-wide adoption prevents the cross-tool surprise of different tools using different patterns.

**Boundary enforcement for single-value fields:** the handler fetches the current value before constructing `.replaced(from: currentValue, to: newValue)`. The user supplies `from:` for multi-value fields directly in the command. `.added` and `.removed` are unreachable from single-value handler code — not guarded by runtime checks, just never constructed.

**Retrofit:** reminders-cli (#147) predates this decision and uses a local `FieldChange<T>` in `ReminderChangeParsing.swift`. A follow-up issue tracks the retrofit to `ValueChange<T>`.

### 2026-04-25 — text-cli three-tier migration complete (#143)

**Decision:** Three tiers introduced — `TextLib` (pure handlers + protocols), `TextMessages` (boundary: `AppleMessageSender`), `TextCLI` (dispatch only). `MessageSender` protocol with `SendResult` return type makes handlers testable with a spy. All contact resolution logic lives in `TextLib/TargetResolver.swift` — not at the boundary — so any future backend can call `resolveTarget` and `requiresContactLookup` without duplicating logic. `AppleMessageSender` is three lines: check if lookup needed, resolve, send.

**Why:** `text` is the lightest migration — two commands, one mutating. The `MessageSender` protocol enables testing `handleSend` without Messages.app or osascript. Contact resolution via `matchContacts` (ContactKit) and `normalizePhone` (TextLib) replaces the old `resolveSendTarget`/`MessageContact` pair, which is now deleted. `makeContactStore()` from ContactStoreFactory owns permission; `StoreFactory` in TextCLI injects it into `AppleMessageSender`.

**Key patterns:**
- `resolveTarget(query:contacts:) -> SendResult` in TextLib — handles phone detection, email detection, name matching, ambiguous throw; returns `SendResult` directly
- `requiresContactLookup(_:) -> Bool` in TextLib — defers contact fetch (and permission prompt) until actually needed
- `handleSend(args:sender:)` receives `any MessageSender`; returns `String`; no contacts parameter
- `handleOpen(opener:)` follows reminders pattern — takes a `(URL) -> Void` closure, no contacts needed
- async `@Test` functions are `func …() async throws` — Swift Testing has no async/sync suite split
- `TextMessages` depends on `ContactKit` (not Contacts framework directly); `text-bin` depends on `ContactStoreFactory`

### 2026-04-25 — Shared contact resolution library added (#150)

**Decision:** Four targets implement the shared contact layer:
- `ContactKit` — pure: `Contact`, `ContactField`, `ContactStore`, `matchContacts`. No framework imports. All Lib targets depend on this.
- `AppleContactKit` — Apple boundary: `AppleContactStore`, `toContact()`, `cleanLabel()`. Links Contacts framework.
- `ContactStoreFactory` — shared factory: `makeContactStore()`. Depends on all backends. All CLI binaries depend on this.
- (future) `GoogleContactKit` — Google boundary, same pattern as `AppleContactKit`.

**Why:** Three tools (contacts, mail, text) each maintained their own contact type and name-matching logic. The shared library is a pre-requisite for #141–143. The three-target split (types / boundary / factory) satisfies FR-004: adding a new backend requires only a new boundary target and an update to `ContactStoreFactory` — zero changes to any tool.

**Why not GetClearKit:** GetClearKit is suite infrastructure (ANSI, arg parsing, commands, update checker). Contact types are domain-specific; placing them in GetClearKit would make it a monolith and obscure the clean layer boundary.

**Scope note:** `MessageContact` deleted in #143 (text-cli), `ContactRecord` deleted in #141 (contacts-cli) — both migrations complete. `MailContact` (mail-cli) remains pending — migration deferred to #142.

**Key patterns:**
- `ContactField: Equatable, Hashable, Sendable` — named type instead of tuple so `Contact` can conform to `Equatable`
- `matchContacts` is a free function, not a protocol requirement — pure, testable, no store dependency
- `toContact()` and `cleanLabel()` are `internal` in `AppleContactKit` — not part of the tool-implementor contract
- `makeContactStore()` in `ContactStoreFactory` is the single entry point for all CLI binaries; concrete backend type never exposed

### 2026-04-29 — mail-cli three-tier migration complete (#142)

**Decision:** Three tiers introduced for mail — `MailLib` (pure handlers + protocol), `MailJMAP` (JMAP boundary), `MailCLI` (dispatch only). Plus `MailClientFactory` — a fourth target mirroring `ContactStoreFactory` for backend selection.

**Key patterns:**
- `MailClient` protocol with `send(_:)`, `saveDraft(_:)`, `find(query:limit:)`, `fetchIdentities()`. Two separate methods for send vs. draft avoids a Bool flag on `OutboundEmail`.
- `OutboundEmail` pure value type with `from: MailIdentity`, `to/cc: [AddressEntry]`, resolved body text, attachment paths. `[AddressEntry]` is the resolved type; `[String]` is the unresolved query type passed to `buildRecipients`.
- `buildRecipients(to: [String], cc: [String], ...)` — symmetric `[String]` for both fields, ready for multi-recipient when the parser supports it.
- `MailClientFactory` wraps backend construction so `main.swift` and all handlers are backend-agnostic. Gmail support (#61) adds a new `GmailClient: MailClient` + backend selection in `MailClientFactory` without touching any handler.
- `Keychain.swift` moved to `MailJMAP` — JMAP credential storage is backend-specific, not suite infrastructure.
- `selectIdentityEmail(from:choice:)` extracted to `MailLib/SetupHandler.swift` — the testable pure function from the interactive setup flow.
- `RecipientResolver` updated to use `Contact` (ContactKit) and `matchContacts()` — `MailContact` deleted.
- `webAppURL` added to `MailConfig` (defaults to Fastmail) — mail has no native app to open, so the URL is config-driven.

**Gmail blockers remaining for #61:** `MailConfig` needs a `backend` field, `MailClientFactory` needs backend dispatch, `makeMailClient(token:)` API is JMAP-specific (Gmail OAuth is browser-based), `SetupCommand` is entirely JMAP-specific.

### 2026-04-29 — calendar-cli three-tier migration complete (#140)

**Decision:** Three tiers introduced for calendar — `CalendarLib` (pure handlers + protocols), `CalendarEventKit` (framework boundary), `CalendarCLI` (dispatch only). Follows reminders-cli as template.

**Key patterns:**
- `CalendarStore` protocol with `resolve` default extension for not-found/ambiguous lookup; `CalendarStoreError` mirrors `ReminderStoreError`.
- `EventItem`, `CalendarItem`, `AttendeeItem` pure value types — no EventKit imports in CalendarLib.
- `SetupHandler` designed for testability: three public pure functions (`numberCalendars`, `parseCalendarTokens`, `buildSubsetTOML`) extracted from the interactive `handleSetup` entry point. Serves as reference implementation for mail-cli's setup flow.
- `handleDefault` returns `String?` (nil when args don't parse as a range) — kept in CalendarLib for testability. `main.swift` `default:` case calls `usage()` directly; bare-range shorthands like `calendar monday` are not supported (use `calendar list monday`).
- `.open` and `.what` dispatched before store construction, matching contacts-cli pattern.
- `parseRange(trailingArgs:default:) throws -> ParsedRange` added to GetClearKit to eliminate the two-line `dropFirst`+`guard` pattern duplicated across WhatHandlers; RemindersLib `WhatHandler` retrofitted.
- Suite type naming: suite types are unprefixed `<Thing>Tests`, module-scoped. `CalendarLibTests.RemoveHandlerTests` and `ContactsLibTests.RemoveHandlerTests` coexist — Swift Testing suites are Swift types, not ObjC-runtime classes, so there is no collision. (Was: `Calendar`-prefixed classes under Quick.)

**hexColor duplication (resolved):** `hexColor` was duplicated between `RemindersEventKit` and `CalendarEventKit` and initially accepted as necessary because CGColor requires CoreGraphics, which can't go in GetClearKit. Later resolved by creating `AppleEventKitSupport` — a shared target that imports CoreGraphics but not EventKit. See 2026-05-06 decision log entry.

**Test coverage:** CalendarLibTests ships with 14 handler spec files + 4 shared/infrastructure specs (CalendarStoreSpec, CalendarResolverSpec, EventFormatterSpec, CalendarWhatHandlerSpec). 1,073 total suite tests (`swift test`, spec 016), 0 failures; ~81.6% aggregate line coverage.

### 2026-04-24 — Three-tier model introduced; reminders-cli complete (#147)

**Decision:** Framework boundary code gets its own package target (`*EventKit`) between the Lib and CLI. The boundary target imports system frameworks and owns type conversion, but contains no business logic — pure field assignment only.

**Why:** With only two tiers, the "conversion layer" in `main.swift` accumulated logic that belonged in the Lib but couldn't be tested. The third tier makes the separation structural and enforceable: anything that's a decision goes in Lib, anything that's `field = value` stays at the boundary.

**Key patterns:**
- Domain types encapsulate lookup decisions: `ReminderList.matches(identifier:title:)` — the boundary passes values, makes no decision.
- Parsing at Lib boundary: `FieldChange<URL>` not `FieldChange<String>` — URL parsing happens in `RemindersLib`, not `RemindersEventKit`.
- Handler functions return `String`, throw `ReminderHandlerError` — fully testable via `SpyStore`.
- `ReminderStore` protocol with `resolve` default extension for not-found/ambiguous lookup.

**Test coverage:** RemindersLib is at ~92.6% line coverage (`xcrun llvm-cov`, spec 016) including structural zeros (`WhatHandler`, `OpenHandler`, `UsageText`). Testable code coverage is ~98%. `hexColor` moved from RemindersLib to RemindersEventKit (framework type conversion belongs at the boundary) — CalendarDot.swift is now 100% covered and has no framework imports.

**Template:** reminders-cli is the reference implementation. #140–143 follow this pattern for the other four tools.


### 2026-05-06 — AppleEventKitSupport added for shared CoreGraphics utilities (#164)

**Decision:** New target `AppleEventKitSupport` owns utilities that operate on CoreGraphics types and are needed by multiple EventKit boundary targets. It imports CoreGraphics only — not EventKit, not Foundation. Both `RemindersEventKit` and `CalendarEventKit` depend on it; `GetClear` (which uses CGColor for ANSI terminal output) also depends on it.

**Why:** `hexColor(from: CGColor?)` was duplicated verbatim in `RemindersEventKit` and `CalendarEventKit` with no tests. The duplication was initially accepted because CoreGraphics can't go in the pure-Foundation GetClearKit. The real solution was a fourth shared target with a narrower constraint. The same session revealed that `calendarDot` in `RecapFormatter` and `mimeType(for:)` in `JMAPClient` were also private pure functions at the wrong layer — both moved to their respective Lib targets.

**The pattern this established:** A `private func` in a boundary file whose signature contains no framework types has no reason to be there. It's a pure function that belongs in Lib (or a shared support target) where it can be tested. See "Auditing for boundary leakage" in the layer model section.

### 2026-04-10 — Business logic extraction made a pre-launch blocker

**Decision:** All business logic must be extracted from `main.swift` into Lib targets before public release. This is a quality gate, not a post-launch cleanup.

**Why:** Five main.swift files averaging 500+ lines contain untested logic — date parsing, field updates, protocol details, formatting. The audit (2026-04-10) found 15 categories of structural problems. Shipping with this structure means shipping with untestable code and no path to improving it without a full rewrite.

**Issues:** #35 (reminders), #36 (calendar), #37 (contacts), #38 (mail), #39 (text). Test coverage tracked in #41–45.

### 2026-04-10 — Engineering disciplines encoded in design.md

**Decision:** Code quality expectations for this project — including expectations of Claude — are recorded in `design.md` under "Engineering disciplines — inviolable." These are not guidelines; they are the standard.

**Why:** Code quality issues went unraised across multiple sessions. The `main.swift` bloat, duplication of the `what` command, and string-literal command names were all visible but never flagged. The disciplines section makes the expectation explicit and durable.

