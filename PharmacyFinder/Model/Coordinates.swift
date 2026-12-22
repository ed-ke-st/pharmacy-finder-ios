import Foundation

/// A point on the globe. It can only be created with a possible latitude and longitude,
/// so the rest of the app never has to check again.
struct Coordinates: Equatable, Sendable {
    let latitude: Double
    let longitude: Double

    /// Mean Earth radius in metres. The web app uses the same value.
    static let earthRadiusMetres = 6_371_008.8

    init?(latitude: Double, longitude: Double) {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180
        else { return nil }
        self.latitude = latitude
        self.longitude = longitude
    }

    /// Straight-line (great-circle) distance by the haversine formula.
    /// `CLLocation.distance(from:)` uses another Earth model, so it would not match the web app.
    func distance(to other: Coordinates) -> Double {
        let radians = Double.pi / 180
        let halfLatitude = (other.latitude - latitude) * radians / 2
        let halfLongitude = (other.longitude - longitude) * radians / 2
        let h = pow(sin(halfLatitude), 2)
            + cos(latitude * radians) * cos(other.latitude * radians) * pow(sin(halfLongitude), 2)
        // Rounding can push h just past 1 for opposite points, where asin gives NaN.
        return 2 * Self.earthRadiusMetres * asin(min(1, h).squareRoot())
    }
}
