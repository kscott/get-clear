// TextPaddingSpec.swift
//
// Tests for GetClearKit TextPadding — column padding for list output.

import GetClearKit
import Testing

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

@Suite("rightPad")
struct RightPadTests {
    @Test("pads a short string on the right to the specified width")
    func padsShortString() {
        #expect("5".rightPad(3) == "5  ")
    }

    @Test("does not truncate a string that exceeds width")
    func noTruncateOverWidth() {
        #expect("12345".rightPad(3) == "12345")
    }
}
