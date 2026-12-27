import Foundation

/// Sunrise, sunset and civil twilight computed on the device (sunrise equation,
/// accurate to about a minute), so no web service is needed for sun times.
enum SolarCalculator {
    private static let julianDayOf2000 = 2451545.0          // 2000-01-01 12:00 UTC
    private static let julianDayOfUnixEpoch = 2440587.5     // 1970-01-01 00:00 UTC
    private static let obliquity = 23.4397                  // Earth's axial tilt, degrees

    /// Sun altitude at sunrise/sunset: refraction plus the sun's radius
    private static let sunriseAltitude = -0.833
    /// Sun altitude at the start/end of civil twilight
    private static let civilTwilightAltitude = -6.0

    /// Sun times for the calendar day that contains `date` in `timeZone`
    static func sunTimes(on date: Date, latitude: Double, longitude: Double, timeZone: TimeZone) -> SunTimes {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let localNoon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date

        // Day number since 2000-01-01, then the mean solar noon at this longitude
        let julianDay = localNoon.timeIntervalSince1970 / 86400 + julianDayOfUnixEpoch
        let dayNumber = (julianDay - julianDayOf2000 + 0.0008).rounded()
        let meanSolarNoon = dayNumber - longitude / 360

        let meanAnomaly = normalizedDegrees(357.5291 + 0.98560028 * meanSolarNoon)
        let center = 1.9148 * sin(radians(meanAnomaly))
            + 0.0200 * sin(radians(2 * meanAnomaly))
            + 0.0003 * sin(radians(3 * meanAnomaly))
        let eclipticLongitude = normalizedDegrees(meanAnomaly + center + 180 + 102.9372)
        let solarTransit = julianDayOf2000 + meanSolarNoon
            + 0.0053 * sin(radians(meanAnomaly))
            - 0.0069 * sin(radians(2 * eclipticLongitude))
        let declination = asin(sin(radians(eclipticLongitude)) * sin(radians(obliquity)))

        func event(altitude: Double, morning: Bool) -> Date {
            let latitudeRadians = radians(latitude)
            let cosHourAngle = (sin(radians(altitude)) - sin(latitudeRadians) * sin(declination))
                / (cos(latitudeRadians) * cos(declination))
            // Clamped for polar day/night, which never happens on Swiss lakes
            let hourAngle = degrees(acos(min(1, max(-1, cosHourAngle))))
            let julian = solarTransit + (morning ? -hourAngle : hourAngle) / 360
            return Date(timeIntervalSince1970: (julian - julianDayOfUnixEpoch) * 86400)
        }

        return SunTimes(
            sunrise: event(altitude: sunriseAltitude, morning: true),
            sunset: event(altitude: sunriseAltitude, morning: false),
            civilTwilightBegin: event(altitude: civilTwilightAltitude, morning: true),
            civilTwilightEnd: event(altitude: civilTwilightAltitude, morning: false)
        )
    }

    private static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
    private static func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
    private static func normalizedDegrees(_ value: Double) -> Double {
        let remainder = value.truncatingRemainder(dividingBy: 360)
        return remainder < 0 ? remainder + 360 : remainder
    }
}
