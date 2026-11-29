// MailFormatterSpec.swift
//
// Tests for MailLib MailFormatter — email date and address formatting.

import Foundation
import GetClearKit
import MailLib
import Testing

@Suite("formatAddress")
struct FormatAddressTests {
    @Test("formats name and email together")
    func nameAndEmail() {
        let addr: [String: Any] = ["name": "Alice", "email": "alice@example.com"]
        #expect(formatAddress(addr) == "Alice <alice@example.com>")
    }

    @Test("returns just the email when name is empty")
    func emailWhenNameEmpty() {
        let addr: [String: Any] = ["name": "", "email": "alice@example.com"]
        #expect(formatAddress(addr) == "alice@example.com")
    }

    @Test("returns just the email when name is missing")
    func emailWhenNameMissing() {
        let addr: [String: Any] = ["email": "alice@example.com"]
        #expect(formatAddress(addr) == "alice@example.com")
    }
}

private let confAlice = AddressEntry(name: "Alice", email: "alice@example.com")
private let confBob = AddressEntry(name: "Bob", email: "bob@example.com")

@Suite("formatSendConfirmation")
struct FormatSendConfirmationTests {
    @Suite("sent, no cc, no subject")
    struct SentNoCcNoSubject {
        @Test("returns a sent confirmation with bold recipient")
        func sentConfirmationWithRecipient() {
            let result = formatSendConfirmation(to: "alice@example.com", cc: [], subject: "", isDraft: false)
            #expect(result.contains("alice@example.com"))
        }
    }

    @Suite("sent with subject")
    struct SentWithSubject {
        @Test("includes the subject")
        func includesSubject() {
            let result = formatSendConfirmation(to: "alice@example.com", cc: [], subject: "Lunch?", isDraft: false)
            #expect(result.contains("Lunch?"))
        }
    }

    @Suite("sent with cc")
    struct SentWithCc {
        @Test("includes the cc recipient")
        func includesCcRecipient() {
            let result = formatSendConfirmation(to: "alice@example.com", cc: [confBob], subject: "", isDraft: false)
            #expect(result.contains("bob@example.com"))
        }

        @Test("includes multiple cc recipients")
        func includesMultipleCcRecipients() {
            let result = formatSendConfirmation(to: "alice@example.com", cc: [confAlice, confBob], subject: "", isDraft: false)
            #expect(result.contains("Alice"))
            #expect(result.contains("Bob"))
        }
    }

    @Suite("draft")
    struct Draft {
        @Test("says Saved draft")
        func saysSavedDraft() {
            let result = formatSendConfirmation(to: "alice@example.com", cc: [], subject: "", isDraft: true)
            #expect(result.contains("draft"))
        }

        @Test("includes the subject in a draft confirmation")
        func includesSubjectInDraft() {
            let result = formatSendConfirmation(to: "alice@example.com", cc: [], subject: "Re: Lunch", isDraft: true)
            #expect(result.contains("Re: Lunch"))
        }
    }
}

@Suite("formatAddresses")
struct FormatAddressesTests {
    @Test("joins multiple addresses with commas")
    func joinsWithCommas() {
        let addrs: [[String: Any]] = [
            ["name": "Alice", "email": "alice@example.com"],
            ["name": "Bob", "email": "bob@example.com"]
        ]
        #expect(formatAddresses(addrs) == "Alice <alice@example.com>, Bob <bob@example.com>")
    }

    @Test("returns empty string for empty list")
    func emptyForEmptyList() {
        #expect(formatAddresses([]) == "")
    }
}

@Suite("leftPad")
struct LeftPadTests {
    @Test("pads a short string to the specified width")
    func padsShortString() {
        #expect("5".leftPad(3) == "  5")
    }

    @Test("does not truncate a string that is already at width")
    func noTruncateAtWidth() {
        #expect("123".leftPad(3) == "123")
    }

    @Test("does not truncate a string that exceeds width")
    func noTruncateOverWidth() {
        #expect("12345".leftPad(3) == "12345")
    }
}

@Suite("formatReceived (Sat, Nov 28, 2026, 4pm in Denver)")
struct FormatReceivedTests {
    private let display: DateDisplay = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_US")
        cal.timeZone = TimeZone(identifier: "America/Denver") ?? .current
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 16)) ?? Date()
        return DateDisplay(clock: Clock(now: now, calendar: cal))
    }()

    @Test("a message from today shows 'today' and the time")
    func today() {
        #expect(formatReceived("2026-11-28T17:30:00Z", display: display) == "today at 10:30\u{202F}AM")
    }

    @Test("a message from yesterday shows 'yesterday' and the time, fractional seconds or not")
    func yesterday() {
        #expect(formatReceived("2026-11-27T23:12:00.000Z", display: display) == "yesterday at 4:12\u{202F}PM")
    }

    @Test("an older message this year shows its date")
    func olderThisYear() {
        #expect(formatReceived("2026-11-25T17:00:00Z", display: display) == "Wed, Nov 25")
    }

    @Test("a message from another year carries the year")
    func pastYear() {
        #expect(formatReceived("2020-06-15T16:00:00Z", display: display) == "Mon, Jun 15, 2020")
    }

    @Test("an unparseable value is returned as is")
    func rawUnchanged() {
        #expect(formatReceived("not-a-date", display: display) == "not-a-date")
    }
}
