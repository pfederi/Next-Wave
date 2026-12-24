import Testing
import Foundation
@testable import Next_Wave

struct FoilDockTests {
    /// Sample answer from Foil Mates for Thalwil (See).
    private let sampleResponse = """
    {"docks":[{"id":"131","name":"Thalwil - Farb","lat":47.293337,"lon":8.571237,
      "distance_m":447,"start_types":["running","static","frog"],
      "parking":true,"wc":true,"url":"https://foilmates.com/spot/HLuigoEn"}]}
    """

    @Test func decodesPartnerResponse() throws {
        let docks = try JSONDecoder().decode(FoilDocksResponse.self, from: Data(sampleResponse.utf8)).docks
        #expect(docks.count == 1)
        let d = try #require(docks.first)
        #expect(d.id == "131")
        #expect(d.name == "Thalwil - Farb")
        #expect(d.latitude == 47.293337)
        #expect(d.longitude == 8.571237)
        #expect(d.distance == 447)
        #expect(d.startTypes == ["running", "static", "frog"])
        #expect(d.hasParking)
        #expect(d.hasWC)
        #expect(d.formattedDistance == "450 m")
    }

    @Test func linksUseTheURLFieldNotTheID() throws {
        let d = try JSONDecoder().decode(FoilDocksResponse.self, from: Data(sampleResponse.utf8)).docks[0]
        #expect(d.spotURL?.absoluteString == "https://foilmates.com/spot/HLuigoEn")
    }

    @Test func toleratesMissingOptionalFieldsAndNumericID() throws {
        let json = """
        {"docks":[{"id":7,"name":"Bare","lat":47.0,"lon":8.0,"distance_m":1200}]}
        """
        let d = try JSONDecoder().decode(FoilDocksResponse.self, from: Data(json.utf8)).docks[0]
        #expect(d.id == "7")
        #expect(d.startTypes.isEmpty)
        #expect(!d.hasParking)
        #expect(!d.hasWC)
        #expect(d.spotURL == nil)
        #expect(d.featureLabels.isEmpty)
    }

    @Test func ignoresNonHTTPSLinks() throws {
        let json = """
        {"docks":[{"id":"1","name":"X","lat":0,"lon":0,"distance_m":0,"url":"javascript:alert(1)"}]}
        """
        let d = try JSONDecoder().decode(FoilDocksResponse.self, from: Data(json.utf8)).docks[0]
        #expect(d.spotURL == nil)
    }

    @Test func distanceFormatting() {
        #expect(FoilDock.formatDistance(0) == "0 m")
        #expect(FoilDock.formatDistance(276) == "280 m")
        #expect(FoilDock.formatDistance(994) == "990 m")
        #expect(FoilDock.formatDistance(996) == "1.0 km")
        #expect(FoilDock.formatDistance(1_940) == "1.9 km")
    }

    @Test func featureLabelsListStartTypesThenInfrastructure() {
        let d = FoilDock(id: "x", name: "x", latitude: 0, longitude: 0, distance: 0,
                         startTypes: ["static", "unknown", "running", "drop", "frog"],
                         hasParking: true, hasWC: true)
        #expect(d.featureLabels == ["Static start", "Running start", "Drop start", "Frog start", "Parking", "WC"])
    }

    @Test func requestCarriesKeyAndQuery() throws {
        let request = FoilDocksAPI.request(latitude: 47.296677, longitude: 8.568049, radius: 3000, apiKey: "test-key")
        #expect(request.value(forHTTPHeaderField: "X-Api-Key") == "test-key")
        let components = try #require(request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) })
        #expect(components.host == "foilmates.com")
        #expect(components.path == "/api/partner/docks/nearby")
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(query == ["lat": "47.296677", "lon": "8.568049", "radius": "3000"])
    }

    @Test func missingKeyFailsWithoutNetworkCall() async {
        let api = FoilDocksAPI(apiKey: "")
        await #expect(throws: FoilDocksAPI.FoilDocksError.self) {
            _ = try await api.nearbyDocks(latitude: 47.3, longitude: 8.57)
        }
    }
}
