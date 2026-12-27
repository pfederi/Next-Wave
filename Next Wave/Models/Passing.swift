import Foundation

/// A boat going past a spot, as returned by
/// `GET https://shipvisualization.nextwaveapp.ch/api/passings?lat=…&lon=…`.
struct Passing: Decodable, Identifiable, Equatable {
    /// When the boat is at the spot (for a stop: the first call of the two).
    let time: Date
    let ship: String
    let course: String
    let from: String
    let to: String
    let destination: String
    /// Direction of travel at the spot, in degrees.
    let heading: Double
    /// Distance in meters between the spot and the boat's route.
    let distanceM: Double
    /// Set when the boat stops at a station right by the spot.
    let stopsAt: Stop?

    struct Stop: Decodable, Equatable {
        let station: String
        /// `nil` at the first station of a journey.
        let arrival: Date?
        /// `nil` at the last station of a journey.
        let departure: Date?
    }

    var id: String { "\(ship)|\(course)|\(from)|\(to)|\(time)" }

    /// Still to come, on a later day: when nothing is left today the server sends tomorrow's boats.
    func isTomorrow(now: Date, calendar: Calendar = .current) -> Bool {
        time > now && !calendar.isDate(time, inSameDayAs: now)
    }

    /// The day whose departures go with a list of pass-bys: tomorrow if all of them are tomorrow's, else today.
    static func departuresDate(for passings: [Passing], now: Date, calendar: Calendar = .current) -> Date {
        guard !passings.isEmpty, passings.allSatisfy({ $0.isTomorrow(now: now, calendar: calendar) }) else { return now }
        return calendar.date(byAdding: .day, value: 1, to: now) ?? now
    }

    enum CodingKeys: String, CodingKey {
        case time, ship, course, from, to, destination, heading
        case distanceM = "distance_m"
        case stopsAt
    }
}

/// Response body of the pass-bys endpoint.
struct PassingsResponse: Decodable {
    let lake: String
    let updatedAt: Date
    let passings: [Passing]

    /// The server writes JavaScript's `toISOString()` dates, with milliseconds.
    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            guard let date = try? Date(value, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO 8601 date: \(value)")
            }
            return date
        }
        return decoder
    }
}
