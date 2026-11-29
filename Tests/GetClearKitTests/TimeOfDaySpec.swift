// TimeOfDaySpec.swift
//
// Tests for GetClearKit TimeOfDay — finding the times written in a string.

import GetClearKit
import Testing

private func times(_ s: String) -> [String] {
    timeMentions(in: s).map { "\($0.hour):\($0.minute)" }
}

@Suite("timeMentions")
struct TimeMentionsTests {
    @Suite("12-hour times")
    struct TwelveHour {
        @Test("an afternoon time adds twelve hours")
        func afternoon() {
            #expect(times("friday 3pm") == ["15:0"])
        }

        @Test("minutes and a space before the meridiem are read")
        func minutesAndSpace() {
            #expect(times("3:30 PM") == ["15:30"])
        }

        @Test("12am is midnight and 12pm is noon")
        func midnightAndNoon() {
            #expect(times("12am to 12pm") == ["0:0", "12:0"])
        }

        @Test("an hour past 12 with a meridiem isn't a time")
        func thirteenPM() {
            #expect(times("13pm").isEmpty)
        }
    }

    @Suite("24-hour times")
    struct TwentyFourHour {
        @Test("a 24-hour time is read anywhere in the text, not only at the end")
        func anywhere() {
            #expect(times("friday 14:30 to 15:45") == ["14:30", "15:45"])
        }

        @Test("a bare number without a colon isn't a time")
        func bareNumber() {
            #expect(times("march 15").isEmpty)
        }

        @Test("an hour past 23 isn't a time")
        func pastTwentyThree() {
            #expect(times("25:00").isEmpty)
        }
    }

    @Test("the mention keeps the text as typed and where it sits")
    func textAndRange() {
        let s = "tomorrow at 9:15am"
        let m = timeMentions(in: s).first
        #expect(m.map { "\($0.text)|\(s[$0.range])" } == "9:15am|9:15am")
    }
}
