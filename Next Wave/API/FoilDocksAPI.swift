import Foundation

/// Fetches the Foil Mates docks near a boat station.
///
/// `GET https://api.nextwaveapp.ch/foil-docks?lat=…&lon=…` passes the Foil Mates
/// partner API answer through unchanged. The partner key stays on that server,
/// which snaps to the nearest station, asks for docks within 1 km and caches
/// each station for 6 hours, the longest Foil Mates allows. The app caches the
/// same way per location and concurrent requests for a station share one call.
actor FoilDocksAPI {
    static let shared = FoilDocksAPI()

    enum FoilDocksError: Error {
        case badStatus(Int)
    }

    private static let endpoint = URL(string: "https://api.nextwaveapp.ch/foil-docks")!
    private let cacheDuration: TimeInterval = 6 * 3600
    private let session: URLSession

    private var cache: [String: (docks: [FoilDock], fetchedAt: Date)] = [:]
    private var inFlight: [String: Task<[FoilDock], Error>] = [:]

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// Docks within `FoilDock.nearbyRadius` of the station, closest first (at most 10).
    func nearbyDocks(latitude: Double, longitude: Double) async throws -> [FoilDock] {
        let key = String(format: "%.5f,%.5f", latitude, longitude)
        if let cached = cache[key], Date().timeIntervalSince(cached.fetchedAt) < cacheDuration {
            return cached.docks
        }
        if let running = inFlight[key] {
            return try await running.value
        }

        let request = Self.request(latitude: latitude, longitude: longitude)
        let session = self.session
        let task = Task { () throws -> [FoilDock] in
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else { throw FoilDocksError.badStatus(status) }
            let docks = try JSONDecoder().decode(FoilDocksResponse.self, from: data).docks
            return docks
                .filter { $0.distance <= Double(FoilDock.nearbyRadius) }
                .sorted { $0.distance < $1.distance }
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }

        let docks = try await task.value
        cache[key] = (docks, Date())
        return docks
    }

    static func request(latitude: Double, longitude: Double) -> URLRequest {
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(format: "%.6f", latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.6f", longitude)),
        ]
        var request = URLRequest(url: components.url!, timeoutInterval: 10)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }
}
