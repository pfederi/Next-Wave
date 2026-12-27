import Testing
import Foundation
@testable import Next_Wave

struct SolarCalculatorTests {
    private let zurich = TimeZone(identifier: "Europe/Zurich")!
    // Same fixed point the app uses (roughly the middle of Lake Lucerne)
    private let latitude = 47.0136
    private let longitude = 8.4324
    // The formula is accurate to about a minute
    private let tolerance: TimeInterval = 120

    private func utc(_ string: String) -> Date {
        ISO8601DateFormatter().date(from: string)!
    }

    /// A time on the given day in Zurich (the calculator must use the local calendar day)
    private func zurichDay(_ day: String, hour: Int = 9) -> Date {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.timeZone = zurich
        return formatter.date(from: "\(day) \(String(format: "%02d", hour)):00")!
    }

    private func expectClose(_ actual: Date, _ expected: String, _ label: String) {
        let difference = abs(actual.timeIntervalSince(utc(expected)))
        #expect(difference < tolerance, "\(label): off by \(Int(difference)) s")
    }

    // Reference values from api.sunrise-sunset.org for the same coordinates
    @Test(arguments: [
        ("2026-03-20", "2026-03-20T04:58:40Z", "2026-03-20T05:28:57Z", "2026-03-20T17:38:30Z", "2026-03-20T18:08:47Z"),
        ("2026-06-21", "2026-06-21T02:51:15Z", "2026-06-21T03:31:04Z", "2026-06-21T19:25:06Z", "2026-06-21T20:04:56Z"),
        ("2026-10-25", "2026-10-25T05:27:31Z", "2026-10-25T05:58:42Z", "2026-10-25T16:21:58Z", "2026-10-25T16:53:09Z"),
        ("2026-12-27", "2026-12-27T06:36:01Z", "2026-12-27T07:11:20Z", "2026-12-27T15:43:15Z", "2026-12-27T16:18:34Z"),
        ("2027-03-28", "2027-03-28T04:42:58Z", "2027-03-28T05:13:29Z", "2027-03-28T17:49:18Z", "2027-03-28T18:19:50Z"),
    ])
    func matchesReference(day: String, twilightBegin: String, sunrise: String, sunset: String, twilightEnd: String) {
        let times = SolarCalculator.sunTimes(on: zurichDay(day), latitude: latitude, longitude: longitude, timeZone: zurich)

        expectClose(times.civilTwilightBegin, twilightBegin, "civil twilight begin")
        expectClose(times.sunrise, sunrise, "sunrise")
        expectClose(times.sunset, sunset, "sunset")
        expectClose(times.civilTwilightEnd, twilightEnd, "civil twilight end")
    }

    @Test func usesTheLocalCalendarDayLateInTheEvening() {
        // Any time during the Zurich day must give that day's times
        let early = SolarCalculator.sunTimes(on: zurichDay("2026-12-27", hour: 0), latitude: latitude, longitude: longitude, timeZone: zurich)
        let late = SolarCalculator.sunTimes(on: zurichDay("2026-12-27", hour: 23), latitude: latitude, longitude: longitude, timeZone: zurich)

        #expect(early.sunrise == late.sunrise)
        expectClose(late.sunrise, "2026-12-27T07:11:20Z", "sunrise")
    }

    @Test func eventsAreInChronologicalOrder() {
        let times = SolarCalculator.sunTimes(on: zurichDay("2026-08-01"), latitude: latitude, longitude: longitude, timeZone: zurich)

        #expect(times.civilTwilightBegin < times.sunrise)
        #expect(times.sunrise < times.sunset)
        #expect(times.sunset < times.civilTwilightEnd)
    }
}
