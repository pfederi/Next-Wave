import Foundation

/// The boat station closest to a point, from the app's own station data.
enum NearestStation {
    static func find(latitude: Double, longitude: Double, in lakes: [Lake],
                     maxDistance: Double = 5_000) -> (station: Lake.Station, lake: Lake, distance: Double)? {
        var nearest: (station: Lake.Station, lake: Lake, distance: Double)?
        for lake in lakes {
            for station in lake.stations {
                guard let coordinates = station.coordinates else { continue }
                let distance = GeoMath.distance(lat1: latitude, lon1: longitude,
                                                lat2: coordinates.latitude, lon2: coordinates.longitude)
                if distance <= maxDistance, distance < (nearest?.distance ?? .infinity) {
                    nearest = (station, lake, distance)
                }
            }
        }
        return nearest
    }
}
