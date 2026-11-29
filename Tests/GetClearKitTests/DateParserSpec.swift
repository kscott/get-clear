// DateParserSpec.swift
//
// Tests for GetClearKit DateParser — a day phrase with an optional time, at a pinned clock.

import Foundation
import GetClearKit
import Testing

private let cal = testCalendar()

/// Saturday, November 28, 2026 at 4pm.
private let clock = pinnedClock(2026, 11, 28, 16)

private func pd(_ input: String) -> ParsedDate? {
    parseDate(input, clock: clock)
}

private func ymd(_ date: Date) -> DateComponents {
    cal.dateComponents([.year, .month, .day], from: date)
}

private func hm(_ date: Date) -> DateComponents {
    cal.dateComponents([.hour, .minute], from: date)
}

@Suite("parseDate")
struct DateParserTests {
    @Suite("hasTime flag")
    struct HasTimeFlag {
        @Test("is false for a date-only string") func falseForDateOnly() {
            #expect(pd("tomorrow")?.hasTime == false)
        }

        @Test("is false for a weekday-only string") func falseForWeekdayOnly() {
            #expect(pd("friday")?.hasTime == false)
        }

        @Test("is false for month and day only") func falseForMonthDay() {
            #expect(pd("march 15")?.hasTime == false)
        }

        @Test("is true when a time is given alone") func trueForTimeAlone() {
            #expect(pd("3pm")?.hasTime == true)
        }

        @Test("is true for a date combined with time") func trueForDateAndTime() {
            #expect(pd("tomorrow 3pm")?.hasTime == true)
        }

        @Test("is true for a weekday combined with time") func trueForWeekdayAndTime() {
            #expect(pd("friday at 5pm")?.hasTime == true)
        }

        @Test("is true for a 24-hour time") func trueFor24Hour() {
            #expect(pd("14:30")?.hasTime == true)
        }
    }

    @Suite("hasDate flag")
    struct HasDateFlag {
        @Test("is false for a 12-hour time alone") func falseFor12Hour() {
            #expect(pd("3pm")?.hasDate == false)
        }

        @Test("is false for a 12-hour time with minutes") func falseFor12HourMinutes() {
            #expect(pd("8:30pm")?.hasDate == false)
        }

        @Test("is false for a 24-hour time alone") func falseFor24Hour() {
            #expect(pd("14:30")?.hasDate == false)
        }

        @Test("is true for a relative day") func trueForRelativeDay() {
            #expect(pd("tomorrow")?.hasDate == true)
        }

        @Test("is true for a weekday name") func trueForWeekday() {
            #expect(pd("friday")?.hasDate == true)
        }

        @Test("is true for month and day") func trueForMonthDay() {
            #expect(pd("march 15")?.hasDate == true)
        }

        @Test("is true for an ISO date") func trueForIso() {
            #expect(pd("2026-03-15")?.hasDate == true)
        }

        @Test("is true for a weekday combined with time") func trueForWeekdayAndTime() {
            #expect(pd("friday at 5pm")?.hasDate == true)
        }

        @Test("is true for a relative day combined with time") func trueForRelativeAndTime() {
            #expect(pd("tomorrow 3pm")?.hasDate == true)
        }
    }

    @Suite("relative days")
    struct RelativeDays {
        @Test("'today' resolves to today")
        func todayResolves() {
            #expect(pd("today").map { ymd($0.date) } == DateComponents(year: 2026, month: 11, day: 28))
        }

        @Test("'tomorrow' resolves to tomorrow")
        func tomorrowResolves() {
            #expect(pd("tomorrow").map { ymd($0.date) } == DateComponents(year: 2026, month: 11, day: 29))
        }

        @Test("'yesterday' resolves to yesterday")
        func yesterdayResolves() {
            #expect(pd("yesterday").map { ymd($0.date) } == DateComponents(year: 2026, month: 11, day: 27))
        }
    }

    @Suite("weekday names")
    struct WeekdayNames {
        let days = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

        @Test("each weekday resolves to a future date")
        func eachWeekdayFuture() {
            for day in days {
                #expect(pd(day).map { $0.date > clock.now } == true)
            }
        }

        @Test("each weekday is within 7 days from today")
        func eachWeekdayWithinSevenDays() {
            for day in days {
                let diff = pd(day).flatMap {
                    cal.dateComponents([.day], from: clock.calendarToday, to: cal.startOfDay(for: $0.date)).day
                }
                #expect((diff ?? 99) <= 7)
            }
        }
    }

    @Suite("'next' and 'this' prefix")
    struct NextAndThisPrefix {
        @Test("'next friday' resolves to the same date as 'friday'") func nextFriday() {
            #expect(pd("next friday")?.date == pd("friday")?.date)
        }

        @Test("'this friday' resolves to the same date as 'friday'") func thisFriday() {
            #expect(pd("this friday")?.date == pd("friday")?.date)
        }
    }

    @Suite("month and day")
    struct MonthAndDay {
        @Test("'march 15' resolves to March 15 next year")
        func marchNextYear() {
            #expect(pd("march 15").map { ymd($0.date) } == DateComponents(year: 2027, month: 3, day: 15))
        }

        @Test("'january 1' rolls to the future when in the past") func rollsForward() {
            #expect(pd("january 1").map { $0.date >= clock.now } == true)
        }
    }

    @Suite("month, day, and year")
    struct MonthDayYear {
        @Test("'march 10 2027' resolves to that date") func monthDayYear() {
            #expect(pd("march 10 2027").map { ymd($0.date) } == DateComponents(year: 2027, month: 3, day: 10))
        }

        @Test("'march 10, 2027' with comma resolves correctly") func comma() {
            #expect(pd("march 10, 2027").map { ymd($0.date).year } == 2027)
        }

        @Test("'10 march 2027' day-first order resolves correctly") func dayFirst() {
            #expect(pd("10 march 2027").map { ymd($0.date).year } == 2027)
        }

        @Test("two-digit year expands to the 2000s") func twoDigitYear() {
            #expect(pd("january 1 28").map { ymd($0.date).year } == 2028)
        }
    }

    @Suite("ISO date format")
    struct IsoDateFormat {
        @Test("resolves to exactly that date") func iso() {
            #expect(pd("2026-03-15").map { ymd($0.date) } == DateComponents(year: 2026, month: 3, day: 15))
        }
    }

    @Suite("short numeric date format")
    struct ShortNumericDateFormat {
        @Test("'3/15' resolves to March 15") func slash() {
            #expect(pd("3/15").map { ymd($0.date) } == DateComponents(year: 2027, month: 3, day: 15))
        }

        @Test("'3-15' resolves the same as '3/15'") func dash() {
            #expect(pd("3-15")?.date == pd("3/15")?.date)
        }

        @Test("past month/day rolls to the future") func rollsForward() {
            #expect(pd("1/1").map { $0.date >= clock.now } == true)
        }

        @Test("'3/10/2027' resolves to March 10, 2027") func fullYear() {
            #expect(pd("3/10/2027").map { ymd($0.date) } == DateComponents(year: 2027, month: 3, day: 10))
        }

        @Test("two-digit year in US M/D/YY format expands to the 2000s") func usTwoDigit() {
            #expect(pd("3/10/27").map { ymd($0.date).year } == 2027)
        }
    }

    @Suite("time parsing")
    struct TimeParsing {
        @Test("'3pm' is hour 15") func threePm() {
            #expect(pd("3pm").map { hm($0.date).hour } == 15)
        }

        @Test("'10am' is hour 10") func tenAm() {
            #expect(pd("10am").map { hm($0.date).hour } == 10)
        }

        @Test("'12pm' is noon (hour 12)") func noon() {
            #expect(pd("12pm").map { hm($0.date).hour } == 12)
        }

        @Test("'12am' is midnight (hour 0)") func midnightHour() {
            #expect(pd("12am").map { hm($0.date).hour } == 0)
        }

        @Test("'14:30' is 14:30") func military() {
            #expect(pd("14:30").map { hm($0.date) } == DateComponents(hour: 14, minute: 30))
        }

        @Test("'2:45pm' is 14:45") func pmMinutes() {
            #expect(pd("2:45pm").map { hm($0.date) } == DateComponents(hour: 14, minute: 45))
        }

        @Test("a bare time is today, the calendar day")
        func bareTimeToday() {
            #expect(pd("3pm").map { ymd($0.date) } == DateComponents(year: 2026, month: 11, day: 28))
        }
    }

    @Suite("the time as typed")
    struct TimeText {
        @Test("a bare time is kept as typed") func bare() {
            #expect(pd("3pm")?.timeText == "3pm")
        }

        @Test("minutes are kept as typed") func minutes() {
            #expect(pd("tomorrow 3:30pm")?.timeText == "3:30pm")
        }

        @Test("a leading 'at' is dropped") func at() {
            #expect(pd("friday at 12:15am")?.timeText == "12:15am")
        }

        @Test("a date with no time has no time text") func none() {
            #expect(pd("friday")?.timeText == nil)
        }
    }

    @Suite("surprising dates")
    struct Surprising {
        @Test("a bare time is never surprising") func bareTime() {
            #expect(pd("3pm")?.isSurprising == false)
        }

        @Test("today's weekday, a week out, is surprising") func weekOut() {
            #expect(pd("saturday")?.isSurprising == true)
        }
    }

    @Suite("date combined with time")
    struct DateCombinedWithTime {
        @Test("'tomorrow 3pm' is tomorrow at 15:00")
        func tomorrowAtThree() {
            let date = pd("tomorrow 3pm")?.date
            #expect(date.map { cal.dateComponents([.day, .hour], from: $0) } == DateComponents(day: 29, hour: 15))
        }

        @Test("'friday at 5pm' is Friday, Dec 4 at 17:00") func fridayAtFive() {
            let date = pd("friday at 5pm")?.date
            #expect(date.map { cal.dateComponents([.month, .day, .hour], from: $0) } == DateComponents(month: 12, day: 4, hour: 17))
        }

        @Test("'march 15 9am' is March 15 at 9:00") func marchAtNine() {
            let date = pd("march 15 9am")?.date
            #expect(date.map { cal.dateComponents([.month, .day, .hour], from: $0) } == DateComponents(month: 3, day: 15, hour: 9))
        }
    }

    @Suite("abbreviated month names")
    struct AbbreviatedMonthNames {
        @Test("'mar 20, 2026' resolves to March 20, 2026") func mar() {
            #expect(pd("mar 20, 2026").map { ymd($0.date) } == DateComponents(year: 2026, month: 3, day: 20))
        }

        @Test("'dec 31, 2027' resolves to December 31, 2027") func dec() {
            #expect(pd("dec 31, 2027").map { ymd($0.date) } == DateComponents(year: 2027, month: 12, day: 31))
        }
    }

    @Suite("leading 'on' filler")
    struct LeadingOnFiller {
        @Test("'on march 1' resolves the same as 'march 1'") func onBeforeMonthDay() {
            #expect(pd("on march 1")?.date == pd("march 1")?.date)
        }

        @Test("'on friday at 5pm' resolves the same as 'friday at 5pm'") func onBeforeDateAndTime() {
            #expect(pd("on friday at 5pm")?.date == pd("friday at 5pm")?.date)
        }
    }

    @Suite("a yearless date that is today")
    struct YearlessToday {
        @Test("means today, before 9am")
        func beforeNine() {
            let morning = pinnedClock(2027, 3, 15, 8)
            #expect(parseDate("march 15", clock: morning).map { ymd($0.date) } == DateComponents(year: 2027, month: 3, day: 15))
        }

        @Test("means today, after 9am")
        func afterNine() {
            let afternoon = pinnedClock(2027, 3, 15, 16)
            #expect(parseDate("march 15", clock: afternoon).map { ymd($0.date) } == DateComponents(year: 2027, month: 3, day: 15))
        }
    }

    @Suite("invalid input")
    struct InvalidInput {
        @Test("returns nil for unrecognized input") func nilForUnrecognized() {
            #expect(pd("banana") == nil)
        }

        @Test("returns nil for multi-word nonsense") func nilForNonsense() {
            #expect(pd("foo bar baz") == nil)
        }

        @Test("returns nil for a four-word day phrase") func nilForFourWords() {
            #expect(pd("one two three four") == nil)
        }
    }
}

@Suite("formatDate")
struct FormatDateTests {
    let d = testCalendar().date(from: DateComponents(year: 2026, month: 3, day: 15, hour: 14, minute: 30)) ?? Date()

    @Test("date-only format does not contain the time")
    func dateOnlyNoTime() {
        #expect(!formatDate(d, showTime: false).contains("2:30"))
    }

    @Test("date+time format is longer than date-only")
    func dateTimeLonger() {
        #expect(formatDate(d, showTime: true).count > formatDate(d, showTime: false).count)
    }
}
