import Foundation

struct SunTimes {
    let sunrise: Date
    let sunset: Date
    let civilTwilightBegin: Date  // Morgendämmerung beginnt
    let civilTwilightEnd: Date    // Abenddämmerung endet
}

/// Sun times for the twilight indicators, computed on the device (see `SolarCalculator`).
/// Used to come from api.sunrise-sunset.org; the formula gives the same times within
/// about a minute, works offline and cannot fail.
class SunTimeService {
    static let shared = SunTimeService()

    // Zentrale Koordinaten der Schweiz (ungefähr Mitte Vierwaldstättersee)
    private let swissLatitude = 47.0136
    private let swissLongitude = 8.4324

    private let zurichTimeZone = TimeZone(identifier: "Europe/Zurich")!

    private init() {}

    // Kept async throws so existing callers stay unchanged; it never throws.
    func getSunTimes(date: Date) async throws -> SunTimes {
        SolarCalculator.sunTimes(on: date, latitude: swissLatitude, longitude: swissLongitude, timeZone: zurichTimeZone)
    }
}
