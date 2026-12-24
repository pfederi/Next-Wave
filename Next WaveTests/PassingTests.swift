import Testing
import Foundation
@testable import Next_Wave

struct PassingTests {
    /// The response example from the spec (docs/superpowers/specs/2026-12-24-spot-passings-design.md).
    private let sampleResponse = """
    {
      "lake": "Zürichsee",
      "updatedAt": "2026-12-24T09:41:00.000Z",
      "passings": [
        {
          "time": "2026-12-24T10:12:00.000Z",
          "ship": "MS Panta Rhei",
          "course": "7",
          "from": "Thalwil (See)",
          "to": "Rüschlikon (See)",
          "destination": "Zürich Bürkliplatz (See)",
          "heading": 330,
          "distance_m": 180,
          "stopsAt": null
        },
        {
          "time": "2026-12-24T10:31:00.000Z",
          "ship": "MS Wädenswil",
          "course": "9",
          "from": "Oberrieden (See)",
          "to": "Thalwil (See)",
          "destination": "Rapperswil SG (See)",
          "heading": 140,
          "distance_m": 240,
          "stopsAt": { "station": "Thalwil (See)", "arrival": "2026-12-24T10:31:00.000Z", "departure": "2026-12-24T10:33:00.000Z" }
        }
      ]
    }
    """

    /// Wrapper of `stations.json`; the app's own one is private.
    private struct StationsFile: Decodable {
        let lakes: [Lake]
    }

    private func date(_ iso: String) throws -> Date {
        try Date(iso, strategy: .iso8601)
    }

    private func decode(_ json: String) throws -> PassingsResponse {
        try PassingsResponse.decoder().decode(PassingsResponse.self, from: Data(json.utf8))
    }

    /// The app's own station data; the test bundle is hosted by the app.
    private func appLakes() throws -> [Lake] {
        let url = try #require(Bundle.main.url(forResource: "stations", withExtension: "json"))
        return try JSONDecoder().decode(StationsFile.self, from: Data(contentsOf: url)).lakes
    }

    @Test func decodesTheSpecExample() throws {
        let response = try decode(sampleResponse)
        #expect(response.lake == "Zürichsee")
        #expect(response.updatedAt == (try date("2026-12-24T09:41:00Z")))
        #expect(response.passings.count == 2)

        let passing = try #require(response.passings.first)
        #expect(passing.time == (try date("2026-12-24T10:12:00Z")))
        #expect(passing.ship == "MS Panta Rhei")
        #expect(passing.course == "7")
        #expect(passing.from == "Thalwil (See)")
        #expect(passing.to == "Rüschlikon (See)")
        #expect(passing.destination == "Zürich Bürkliplatz (See)")
        #expect(passing.heading == 330)
        #expect(passing.distanceM == 180)
        #expect(passing.stopsAt == nil)

        let stopping = response.passings[1]
        #expect(stopping.distanceM == 240)
        let stop = try #require(stopping.stopsAt)
        #expect(stop.station == "Thalwil (See)")
        #expect(stop.arrival == (try date("2026-12-24T10:31:00Z")))
        #expect(stop.departure == (try date("2026-12-24T10:33:00Z")))
        #expect(passing.id != stopping.id)
    }

    @Test func stopWithoutArrivalDecodes() throws {
        let json = """
        {"lake":"Zürichsee","updatedAt":"2026-12-24T09:41:00.000Z","passings":[
          {"time":"2026-12-24T10:33:00.000Z","ship":"Schiff","course":"9","from":"Thalwil (See)",
           "to":"Oberrieden (See)","destination":"Rapperswil SG (See)","heading":140.5,"distance_m":60.4,
           "stopsAt":{"station":"Thalwil (See)","arrival":null,"departure":"2026-12-24T10:33:00.000Z"}}]}
        """
        let stop = try #require(try decode(json).passings.first?.stopsAt)
        #expect(stop.arrival == nil)
        #expect(stop.departure == (try date("2026-12-24T10:33:00Z")))
    }

    @Test func departuresOfTomorrowOnlyIfEveryRowIsTomorrows() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Zurich"))
        let passings = try decode(sampleResponse).passings
        let onTheDay = try date("2026-12-24T09:00:00Z")
        let dayBefore = try date("2026-12-23T20:00:00Z")

        #expect(Passing.departuresDate(for: passings, now: onTheDay, calendar: calendar) == onTheDay)
        #expect(Passing.departuresDate(for: passings, now: dayBefore, calendar: calendar) == (try date("2026-12-24T20:00:00Z")))
        #expect(Passing.departuresDate(for: [], now: dayBefore, calendar: calendar) == dayBefore)
    }

    @Test func requestHasQueryAndTimeout() throws {
        let request = PassingsAPI.request(latitude: 47.2966, longitude: 8.565)
        let components = try #require(request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) })
        #expect(components.scheme == "https")
        #expect(components.host == "shipvisualization.nextwaveapp.ch")
        #expect(components.path == "/api/passings")
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(query == ["lat": "47.296600", "lon": "8.565000"])
        #expect(request.timeoutInterval == 25)
    }

    @Test func nearestStationWithin5km() throws {
        let nearest = try #require(NearestStation.find(latitude: 47.2966, longitude: 8.565, in: try appLakes()))
        #expect(nearest.station.name == "Thalwil (See)")
        #expect(nearest.lake.name == "Zürichsee")
        #expect(nearest.distance < 400)
    }

    @Test func nearestStationNilFarAway() throws {
        // Bern main station: no boat station within 5 km.
        #expect(NearestStation.find(latitude: 46.948825, longitude: 7.439130, in: try appLakes()) == nil)
    }
}
