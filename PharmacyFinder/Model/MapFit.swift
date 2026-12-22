import MapKit

extension Coordinates {
    var forMapKit: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// Works out what part of the world to show so that every point is inside the visible gap.
enum MapFit {
    /// Room for a pin, which stands above its point, and for the zoom buttons on the right.
    static let pinMargins = UIEdgeInsets(top: 72, left: 36, bottom: 36, right: 68)
    /// Close enough to read street names, but not closer.
    private static let closestMetresPerPoint = 1.0

    static func rect(
        showing points: [Coordinates], in size: CGSize, margins: UIEdgeInsets = pinMargins
    ) -> MKMapRect? {
        guard let first = points.first, size.width > 0, size.height > 0 else { return nil }
        let box = points.map { MKMapRect(origin: MKMapPoint($0.forMapKit), size: MKMapSize()) }
            .reduce(MKMapRect.null) { $0.union($1) }

        // In a very small gap, let pins touch the edges before giving up on fitting them.
        let usableWidth = max(size.width - margins.left - margins.right, size.width / 3)
        let usableHeight = max(size.height - margins.top - margins.bottom, size.height / 3)
        let closest = closestMetresPerPoint * MKMapPointsPerMeterAtLatitude(first.latitude)
        // Map units per screen point.
        let scale = max(box.width / usableWidth, box.height / usableHeight, closest)

        let shiftX = (margins.right - margins.left) / 2 * scale
        let shiftY = (margins.bottom - margins.top) / 2 * scale
        let width = size.width * scale
        let height = size.height * scale
        return MKMapRect(
            x: box.midX + shiftX - width / 2, y: box.midY + shiftY - height / 2,
            width: width, height: height
        )
    }
}

/// Which pharmacies get a dot, and how large it is.
///
/// Circles on the map are measured in metres, so their radius follows the zoom to look constant.
/// It changes in steps, because each change redraws every dot.
struct DotLayer: Equatable {
    let area: MKMapRect
    /// In metres.
    let radius: Double

    init(covering visible: MKMapRect, width: Double) {
        // One screen extra on each side, so a short drag needs no change.
        area = visible.insetBy(dx: -visible.width, dy: -visible.height)
        radius = Self.radius(for: visible, width: width)
    }

    /// The same layer while it still fits what the map shows.
    func updated(for visible: MKMapRect, width: Double) -> DotLayer {
        let isGoodEnough = area.contains(visible) && radius == Self.radius(for: visible, width: width)
        return isGoodEnough ? self : DotLayer(covering: visible, width: width)
    }

    private static func radius(for visible: MKMapRect, width: Double) -> Double {
        let latitude = MKMapPoint(x: visible.midX, y: visible.midY).coordinate.latitude
        let metresPerPoint = visible.width / max(width, 1) / MKMapPointsPerMeterAtLatitude(latitude)
        let step = pow(2, (log2(metresPerPoint) * 2).rounded() / 2)
        return step * (step > 300 ? 2 : 4)
    }
}
