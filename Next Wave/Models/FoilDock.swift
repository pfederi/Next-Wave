import Foundation

/// A pumpfoil dock (spot) from the Foil Mates partner API, as returned for one
/// boat station by `GET https://foilmates.com/api/partner/docks/nearby`.
struct FoilDock: Decodable, Identifiable, Equatable {
    /// Foil Mates spot id. Not usable for links: those use `spotURL`.
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    /// Distance in meters from the coordinates the docks were requested for.
    let distance: Double
    /// Start type codes: "drop", "running", "static", "frog". May be empty.
    let startTypes: [String]
    let hasParking: Bool
    let hasWC: Bool
    /// Universal link into the Foil Mates app (per-spot token, e.g.
    /// `https://foilmates.com/spot/HLuigoEn`). Without the app installed it
    /// opens Foil Mates' web page for the spot.
    let spotURL: URL?

    enum CodingKeys: String, CodingKey {
        case id, name
        case latitude = "lat"
        case longitude = "lon"
        case distance = "distance_m"
        case startTypes = "start_types"
        case hasParking = "parking"
        case hasWC = "wc"
        case spotURL = "url"
    }

    init(id: String, name: String, latitude: Double, longitude: Double, distance: Double,
         startTypes: [String] = [], hasParking: Bool = false, hasWC: Bool = false, spotURL: URL? = nil) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.distance = distance
        self.startTypes = startTypes
        self.hasParking = hasParking
        self.hasWC = hasWC
        self.spotURL = spotURL
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // The id is a string today; accept a number too so a type change doesn't drop every dock.
        if let stringId = try? c.decode(String.self, forKey: .id) {
            id = stringId
        } else {
            id = String(try c.decode(Int.self, forKey: .id))
        }
        name = try c.decode(String.self, forKey: .name)
        latitude = try c.decode(Double.self, forKey: .latitude)
        longitude = try c.decode(Double.self, forKey: .longitude)
        distance = try c.decode(Double.self, forKey: .distance)
        startTypes = try c.decodeIfPresent([String].self, forKey: .startTypes) ?? []
        hasParking = try c.decodeIfPresent(Bool.self, forKey: .hasParking) ?? false
        hasWC = try c.decodeIfPresent(Bool.self, forKey: .hasWC) ?? false
        spotURL = (try c.decodeIfPresent(String.self, forKey: .spotURL))
            .flatMap(URL.init(string:))
            .flatMap { $0.scheme == "https" ? $0 : nil }
    }

    /// Radius around a station within which a dock counts as "nearby".
    /// api.nextwaveapp.ch/foil-docks asks Foil Mates for this same radius
    /// (at most the 10 closest docks); a larger value here needs a server change.
    static let nearbyRadius: Int = 1_000

    /// Opens the Foil Mates app (the scheme their own web landing pages use).
    static let appURL = URL(string: "foilmates://")!

    /// Foil Mates in the App Store, the fallback when the app isn't installed.
    static let appStoreURL = URL(string: "https://apps.apple.com/ch/app/foil-mates/id6514323603")!

    var formattedDistance: String { Self.formatDistance(distance) }

    /// Chips shown under the dock name: start types first, then infrastructure.
    var featureLabels: [String] {
        var labels = startTypes.compactMap(Self.startTypeLabel)
        if hasParking { labels.append("Parking") }
        if hasWC { labels.append("WC") }
        return labels
    }

    static func startTypeLabel(_ code: String) -> String? {
        switch code {
        case "frog": return "Frog start"
        case "static": return "Static start"
        case "running": return "Running start"
        case "drop": return "Drop start"
        default: return nil
        }
    }

    /// "280 m" below one kilometer (rounded to 10 m), "1.9 km" above.
    static func formatDistance(_ meters: Double) -> String {
        if meters < 995 {
            let rounded = Int((meters / 10).rounded()) * 10
            return "\(rounded) m"
        }
        return String(format: "%.1f km", meters / 1000)
    }
}

/// Response body of the Foil Mates nearby-docks endpoint.
struct FoilDocksResponse: Decodable {
    let docks: [FoilDock]
}
