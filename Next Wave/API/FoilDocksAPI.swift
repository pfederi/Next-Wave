import Foundation

/// Fetches the Foil Mates docks near a boat station from their partner API.
///
/// `GET https://foilmates.com/api/partner/docks/nearby?lat=…&lon=…&radius=…`
/// with the header `X-Api-Key`. Foil Mates allows 60 requests per minute and
/// answers may be cached for 6 hours, so results are cached per location and
/// concurrent requests for the same station share one call.
actor FoilDocksAPI {
    static let shared = FoilDocksAPI()

    enum FoilDocksError: Error {
        case missingAPIKey
        case badStatus(Int)
    }

    private static let endpoint = URL(string: "https://foilmates.com/api/partner/docks/nearby")!
    private let cacheDuration: TimeInterval = 6 * 3600
    private let apiKey: String
    private let session: URLSession

    private var cache: [String: (docks: [FoilDock], fetchedAt: Date)] = [:]
    private var inFlight: [String: Task<[FoilDock], Error>] = [:]

    init(apiKey: String = Config.foilMatesApiKey, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.session = session
    }

    /// Docks within `radius` meters of the point, closest first (at most 10).
    func nearbyDocks(latitude: Double, longitude: Double,
                     radius: Int = FoilDock.nearbyRadius) async throws -> [FoilDock] {
        guard !apiKey.isEmpty else { throw FoilDocksError.missingAPIKey }

        let key = String(format: "%.5f,%.5f,%d", latitude, longitude, radius)
        if let cached = cache[key], Date().timeIntervalSince(cached.fetchedAt) < cacheDuration {
            return cached.docks
        }
        if let running = inFlight[key] {
            return try await running.value
        }

        let request = Self.request(latitude: latitude, longitude: longitude, radius: radius, apiKey: apiKey)
        let session = self.session
        let task = Task { () throws -> [FoilDock] in
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else { throw FoilDocksError.badStatus(status) }
            let docks = try JSONDecoder().decode(FoilDocksResponse.self, from: data).docks
            return docks
                .filter { $0.distance <= Double(radius) }
                .sorted { $0.distance < $1.distance }
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }

        let docks = try await task.value
        cache[key] = (docks, Date())
        return docks
    }

    static func request(latitude: Double, longitude: Double, radius: Int, apiKey: String) -> URLRequest {
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(format: "%.6f", latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.6f", longitude)),
            URLQueryItem(name: "radius", value: String(radius)),
        ]
        var request = URLRequest(url: components.url!, timeoutInterval: 10)
        request.setValue(apiKey, forHTTPHeaderField: "X-Api-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }
}
