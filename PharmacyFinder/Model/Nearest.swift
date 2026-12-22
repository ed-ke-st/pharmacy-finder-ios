/// A pharmacy and how far it is from the search's starting point.
struct RankedPharmacy: Equatable, Identifiable, Sendable {
    let pharmacy: Pharmacy
    /// Metres, not rounded.
    let distance: Double

    var id: String { pharmacy.id }
}

/// The `count` closest pharmacies, closest first. Exact ties go to the lower id.
func findNearest(from origin: Coordinates, in pharmacies: [Pharmacy], count: Int) -> [RankedPharmacy] {
    let ranked = pharmacies
        .map { RankedPharmacy(pharmacy: $0, distance: origin.distance(to: $0.coordinates)) }
        .sorted { ($0.distance, $0.id) < ($1.distance, $1.id) }
    return Array(ranked.prefix(count))
}

extension [RankedPharmacy] {
    /// True when the location is too rough to say which of the first two is closer.
    /// Each distance can be off by up to `accuracy`, in opposite directions.
    func isTooCloseToCall(accuracy: Double) -> Bool {
        guard count >= 2 else { return false }
        return self[1].distance - self[0].distance < 2 * accuracy
    }

    /// The results worth fitting on the map together. A far-off one would zoom the map
    /// out until the nearest was a speck, so it is left for the person to pick.
    var fittingOneView: [RankedPharmacy] {
        guard let nearest = first else { return [] }
        let limit = Swift.max(2_000, nearest.distance * 3)
        return filter { $0.distance <= limit }
    }
}
