import Foundation

enum PassingsError: Error {
    /// The point is more than 5 km from every lake's boat stations.
    case noLakeNearby
    case badStatus(Int)
}

/// Fetches the next boats passing a spot from the shipvisualization server.
/// Nothing is cached here; the server caches the timetables.
actor PassingsAPI {
    static let shared = PassingsAPI()

    private static let endpoint = URL(string: "https://shipvisualization.nextwaveapp.ch/api/passings")!
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func passings(latitude: Double, longitude: Double) async throws -> PassingsResponse {
        let request = Self.request(latitude: latitude, longitude: longitude)
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 { throw PassingsError.noLakeNearby }
        guard (200..<300).contains(status) else { throw PassingsError.badStatus(status) }
        return try PassingsResponse.decoder().decode(PassingsResponse.self, from: data)
    }

    static func request(latitude: Double, longitude: Double) -> URLRequest {
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(format: "%.6f", latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.6f", longitude)),
        ]
        // The server's first request of a lake per day loads all timetables (up to ~17 s).
        var request = URLRequest(url: components.url!, timeoutInterval: 25)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }
}
