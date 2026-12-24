import Foundation

/// A spot on a lake shared as a link: "which boats pass here?"
struct SpotLink: Identifiable, Equatable {
    let latitude: Double
    let longitude: Double
    let name: String?

    var id: String { "\(latitude),\(longitude),\(name ?? "")" }
    var title: String { "Boats passing \(name ?? "this spot")" }
}

/// The links the app understands (universal links and the nextwave:// scheme).
enum DeepLink: Equatable {
    /// `date` is only set if the link carries one.
    case station(uic: String?, name: String?, date: Date?)
    case spot(SpotLink)

    private static let maxSpotNameLength = 60

    static func parse(_ url: URL) -> DeepLink? {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        func queryValue(_ name: String) -> String? {
            components?.queryItems?.first(where: { $0.name == name })?.value
        }

        func spot() -> DeepLink? {
            guard let latitude = queryValue("lat").flatMap(Double.init),
                  let longitude = queryValue("lon").flatMap(Double.init),
                  (-90.0...90.0).contains(latitude),
                  (-180.0...180.0).contains(longitude) else {
                return nil
            }
            // "+" is a space, as web forms and URLSearchParams write it; a literal "+" arrives as %2B.
            let rawName = components?.percentEncodedQueryItems?.first(where: { $0.name == "name" })?.value
            let decodedName = rawName?.replacingOccurrences(of: "+", with: "%20").removingPercentEncoding ?? ""
            // Trimmed again after the cut, which can end on a space.
            let name = String(decodedName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxSpotNameLength))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return .spot(SpotLink(latitude: latitude,
                                  longitude: longitude,
                                  name: name.isEmpty ? nil : name))
        }

        switch url.scheme?.lowercased() {
        case "https", "http":
            // https://nextwaveapp.ch/s/{uic} or /p?lat=&lon=&name= (trailing slash ignored)
            let host = url.host?.lowercased()
            guard host == "nextwaveapp.ch" || host == "www.nextwaveapp.ch" else { return nil }
            let path = url.pathComponents.filter { $0 != "/" }
            if path == ["p"] { return spot() }
            guard path.count == 2, path[0] == "s" else { return nil }
            return .station(uic: path[1], name: nil, date: nil)

        case "nextwave":
            // nextwave://spot?lat=&lon=&name=
            if url.host == "spot" { return spot() }
            // nextwave://station?uic=<uic> or ?name=<name>, optional &date=yyyy-MM-dd
            guard url.host == "station" else { return nil }
            let uic = queryValue("uic")
            let name = queryValue("name")
            guard uic != nil || name != nil else { return nil }

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            let date = queryValue("date").flatMap(formatter.date(from:))
            return .station(uic: uic, name: name, date: date)

        default:
            return nil
        }
    }
}
