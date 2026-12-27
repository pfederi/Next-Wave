import Testing
import Foundation
@testable import Next_Wave

struct SessionMetricsTests {
    private func pt(_ t: TimeInterval, _ lat: Double, _ lon: Double, _ speed: Double) -> GPXPoint {
        GPXPoint(time: Date(timeIntervalSince1970: t), lat: lat, lon: lon, ele: nil,
                 speed: speed, cumulativeDistance: nil)
    }

    @Test func haversineKnownDistance() {
        let d = GeoMath.distance(lat1: 47.0, lon1: 8.0, lat2: 47.001, lon2: 8.0)
        #expect(abs(d - 111.2) < 2.0)   // ~111 m per 0.001° latitude
    }

    @Test func longestRideResetsOnSlowPoint() {
        let pts = [
            pt(0, 47.000, 8.0, 5.0),
            pt(1, 47.001, 8.0, 5.0),
            pt(2, 47.002, 8.0, 1.0),   // below threshold → breaks the ride
            pt(3, 47.003, 8.0, 5.0),
        ]
        let m = SessionMetrics.compute(from: pts)!
        #expect(m.maxSpeed == 5.0)
        // With speed samples, distance is ∫ speed dt (trapezoidal), not the location diffs:
        // segments are (5+5)/2·1 = 5 m, (5+1)/2·1 = 3 m, (1+5)/2·1 = 3 m.
        #expect(abs(m.longestRideDistance - 5) < 0.001)  // the ride before the slow point
        #expect(abs(m.totalDistance - 11) < 0.001)
    }

    @Test func distanceFallsBackToLocationsWithoutSpeed() {
        let pts = [0.0, 1, 2, 3].map { i in
            GPXPoint(time: Date(timeIntervalSince1970: i * 30), lat: 47.0 + i * 0.001, lon: 8.0,
                     ele: nil, speed: nil, cumulativeDistance: nil)
        }
        let m = SessionMetrics.compute(from: pts)!
        #expect(m.totalDistance > 320 && m.totalDistance < 340)  // three ~111 m segments
        #expect(abs(m.maxSpeed - 111.2 / 30) < 0.1)              // derived from distance / time
    }

    @Test func tooFewPointsReturnsNil() {
        #expect(SessionMetrics.compute(from: [pt(0, 47, 8, 5)]) == nil)
    }
}
