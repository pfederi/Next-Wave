import Testing
import Foundation
import CoreLocation
@testable import Next_Wave

struct WeatherRequestTests {
    @Test func forecastGoesThroughTheNextWaveAPIWithoutAKey() throws {
        let url = try #require(WeatherAPI.forecastURL(for: CLLocationCoordinate2D(latitude: 47.283303, longitude: 8.6095295)))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })

        #expect(components.scheme == "https")
        #expect(components.host == "api.nextwaveapp.ch")
        #expect(components.path == "/weather")
        #expect(query["lat"] == "47.283303")
        #expect(query["lon"] == "8.6095295")
        // The OpenWeather key lives on the server now
        #expect(query["appid"] == nil)
    }
}
