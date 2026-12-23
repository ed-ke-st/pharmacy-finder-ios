import Foundation
import MapKit
import Testing

@testable import PharmacyFinder

/// The cases in `behavior.v1.json`, which the web app runs too.
private struct Fixtures: Decodable {
    struct Distance: Decodable, CustomTestStringConvertible {
        let name: String
        let from, to: [Double]
        let metres: Double
        var testDescription: String { name }
    }
    struct Nearest: Decodable, CustomTestStringConvertible {
        let name: String
        let from: [Double]
        let pharmacies: [Row]
        let order: [String]
        var testDescription: String { name }
    }
    /// ["id", latitude, longitude]
    struct Row: Decodable {
        let id: String
        let coordinates: [Double]

        init(from decoder: any Decoder) throws {
            var values = try decoder.unkeyedContainer()
            id = try values.decode(String.self)
            coordinates = [try values.decode(Double.self), try values.decode(Double.self)]
        }
    }
    let earthRadiusMetres, toleranceMetres: Double
    let distances: [Distance]
    let nearest: [Nearest]

    private final class BundleToken {}
    static let data = try! Data(
        contentsOf: Bundle(for: BundleToken.self).url(forResource: "behavior.v1", withExtension: "json")!)
    static let shared = try! JSONDecoder().decode(Fixtures.self, from: data)
}

private func point(_ pair: [Double]) throws -> Coordinates {
    try #require(Coordinates(latitude: pair[0], longitude: pair[1]))
}

private func dataset(_ records: String, date: String = "2026-12-22") -> Data {
    Data(#"{"schemaVersion":1,"snapshotDate":"\#(date)","records":[\#(records)]}"#.utf8)
}

@Suite struct SharedFixtures {
    @Test func usesTheSharedEarthRadius() {
        #expect(Coordinates.earthRadiusMetres == Fixtures.shared.earthRadiusMetres)
    }

    @Test(arguments: Fixtures.shared.distances)
    private func distance(_ item: Fixtures.Distance) throws {
        let (from, to) = (try point(item.from), try point(item.to))
        #expect(abs(from.distance(to: to) - item.metres) < Fixtures.shared.toleranceMetres)
        #expect(abs(from.distance(to: to) - to.distance(to: from)) < 1e-6)
    }

    @Test(arguments: Fixtures.shared.nearest)
    private func nearest(_ item: Fixtures.Nearest) throws {
        let pharmacies = try item.pharmacies.map { makePharmacy($0.id, try point($0.coordinates)) }
        let origin = try point(item.from)
        #expect(findNearest(from: origin, in: pharmacies, count: 10).map(\.id) == item.order)
        #expect(findNearest(from: origin, in: pharmacies.reversed(), count: 10).map(\.id) == item.order)
    }

    /// These include null and text, so they go through the same decoder as the real data.
    @Test func rejectsImpossibleCoordinates() throws {
        let file = try #require(try JSONSerialization.jsonObject(with: Fixtures.data) as? [String: Any])
        let pairs = try #require(file["invalidCoordinates"] as? [[Any]])
        #expect(!pairs.isEmpty)
        for pair in pairs {
            let json = try JSONSerialization.data(withJSONObject: ["latitude": pair[0], "longitude": pair[1]])
            #expect(throws: (any Error).self) { try JSONDecoder().decode(Coordinates.self, from: json) }
        }
        #expect(Coordinates(latitude: .nan, longitude: 25) == nil)
        #expect(Coordinates(latitude: 60, longitude: .infinity) == nil)
    }
}

@Suite struct Ranking {
    private func at(_ distances: Double...) -> [RankedPharmacy] {
        distances.map { RankedPharmacy(pharmacy: makePharmacy("\($0)"), distance: $0) }
    }

    @Test func comparesTheGapWithTwiceTheAccuracy() {
        #expect(at(100, 300).isTooCloseToCall(accuracy: 101))
        #expect(!at(100, 300).isTooCloseToCall(accuracy: 100))
        #expect(!at(100).isTooCloseToCall(accuracy: 5000))
    }

    @Test func fitsNeighboursWithinTwoKilometresOrThreeTimesTheNearest() {
        #expect(at(80, 220, 1900, 2100).fittingOneView.map(\.distance) == [80, 220, 1900])
        #expect(at(5000, 15_000, 15_001).fittingOneView.map(\.distance) == [5000, 15_000])
        #expect(at(34_000, 149_000).fittingOneView.map(\.distance) == [34_000])
        #expect(at().fittingOneView.isEmpty)
    }
}

@Suite struct Datasets {
    private let good = #"{"id":"a","name":"Test Pharmacy","latitude":60,"longitude":25}"#

    @Test func skipsBadAndRepeatedRecords() throws {
        let file = dataset([
            good,
            #"{"id":"a","name":"Repeat","latitude":60,"longitude":25}"#,
            #"{"id":"b","latitude":95,"longitude":25}"#,
            #"{"id":" ","latitude":60,"longitude":25}"#,
            "null", "7",
        ].joined(separator: ","))
        #expect(try AppData(pharmacyFile: file, placeFile: nil).pharmacies.map(\.name) == ["Test Pharmacy"])
    }

    @Test func keepsMissingDetailsMissing() throws {
        let file = dataset(#"{"id":"a","latitude":60,"longitude":25,"name":" "}"#)
        let pharmacy = try #require(try AppData(pharmacyFile: file, placeFile: nil).pharmacies.first)
        #expect(pharmacy.name == nil && pharmacy.street == nil && pharmacy.city == nil)
    }

    @Test(arguments: [
        "null", "[]", "{}", #"{"schemaVersion":2,"snapshotDate":"2026-12-22","records":[]}"#,
        #"{"schemaVersion":1,"snapshotDate":"2026-12-22"}"#, #"{"schemaVersion":1,"records":[]}"#,
        #"{"schemaVersion":1,"snapshotDate":"soon","records":[]}"#,
    ])
    func refusesAnUnknownFile(_ json: String) {
        #expect(throws: (any Error).self) { try AppData(pharmacyFile: Data(json.utf8), placeFile: nil) }
    }

    @Test func worksWithoutPlaces() throws {
        #expect(try AppData(pharmacyFile: dataset(good), placeFile: Data("{}".utf8)).places == nil)
        #expect(try AppData(pharmacyFile: dataset(good), placeFile: dataset(good)).places?.count == 1)
    }
}

@Suite struct ShippedData {
    @Test func isCompleteAndInsideFinland() async throws {
        func recordCount(_ name: String) throws -> Int {
            let url = try #require(Bundle.main.url(forResource: name, withExtension: "json"))
            let file = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
            return try #require(file?["records"] as? [Any]).count
        }
        let data = try await AppData.loadFromBundle()
        let places = try #require(data.places)
        #expect(data.pharmacies.count == (try recordCount("pharmacies.v1")))
        #expect(places.count == (try recordCount("places.v1")))
        #expect((781..<900).contains(data.pharmacies.count))
        #expect(Set(places.map(\.label)).count == places.count)
        for point in data.pharmacies.map(\.coordinates) + places.map(\.coordinates) {
            #expect((59.7...70.1).contains(point.latitude) && (19...31.6).contains(point.longitude))
        }
        for city in places.prefix(5) {
            let nearest = findNearest(from: city.coordinates, in: data.pharmacies, count: 1)
            #expect(try #require(nearest.first).distance < 1000, "\(city.name)")
        }
    }

    @Test(arguments: [
        ("Ii", "Ii"), ("Tervo", "Tervo"), ("Tervola", "Tervola"),
        ("helsinki", "Helsinki"), ("Åbo", "Turku"), ("abo", "Turku"), ("jarvenpaa", "Järvenpää"),
        ("kallio", "Kallio, Helsinki"), ("karkola", "Kärkölä"), ("maarianhamina", "Mariehamn"),
        ("Kallio, Helsinki", "Kallio, Helsinki"), ("kallio helsink", "Kallio, Helsinki"),
    ])
    func findsPlaces(query: String, label: String) async throws {
        let places = try #require(try await AppData.loadFromBundle().places)
        #expect(places.matching(query).first?.label == label)
    }

    @Test func findsNothingForBlankOrUnknownText() async throws {
        let places = try #require(try await AppData.loadFromBundle().places)
        #expect(places.matching("  ").isEmpty)
        #expect(places.matching("zzzz").isEmpty)
    }
}

@Suite struct Formatting {
    @Test(arguments: [
        (0, "under 10 m"), (87, "90 m"), (994, "990 m"), (996, "1.0 km"), (1234, "1.2 km"),
        (9960, "10 km"), (140_600, "141 km"),
    ] as [(Double, String)])
    func distances(metres: Double, shown: String) {
        #expect(formatDistance(metres) == shown)
    }

    @Test func writesUnitsOutForVoiceOver() {
        #expect(spokenDistance(87) == "90 metres")
        #expect(spokenDistance(1234) == "1.2 kilometres")
    }

    @Test func datesDoNotShiftWithTheTimeZone() throws {
        let data = try AppData(pharmacyFile: dataset(""), placeFile: nil)
        #expect(formatDate(data.snapshotDate) == "22 December 2026")
    }
}

@Suite struct MapFitting {
    @Test(arguments: [CGSize(width: 402, height: 300), CGSize(width: 402, height: 170), CGSize(width: 780, height: 1000)])
    func keepsEveryPinInsideTheGap(size: CGSize) throws {
        let points = try [[60.17, 24.94], [60.18, 24.95], [60.16, 24.90]].map(point)
        let rect = try #require(MapFit.rect(showing: points, in: size))
        #expect(abs(rect.width / rect.height - size.width / size.height) < 0.001)
        for point in points.map({ MKMapPoint($0.forMapKit) }) {
            let x = (point.x - rect.minX) / rect.width * size.width
            let y = (point.y - rect.minY) / rect.height * size.height
            #expect(x > 20 && x < size.width - 60)
            #expect(y > 56 && y < size.height - 10)
        }
    }

    /// Redrawing the dots makes the map report its position again, so a small change must be ignored.
    @Test func keepsTheDotsThroughSmallMoves() {
        let visible = MKMapRect(x: 1.5e8, y: 7.5e7, width: 10_000, height: 10_000)
        let dots = DotLayer(covering: visible, width: 400)
        #expect(dots.updated(for: visible.offsetBy(dx: 500, dy: 500), width: 400) == dots)
        #expect(dots.updated(for: visible.insetBy(dx: 10, dy: 10), width: 400) == dots)
        #expect(dots.updated(for: visible.offsetBy(dx: 20_000, dy: 0), width: 400) != dots)
        #expect(dots.updated(for: visible.insetBy(dx: 2500, dy: 2500), width: 400).radius < dots.radius)
    }

    @Test func doesNotZoomInTooFar() throws {
        let one = try point([60, 25])
        let rect = try #require(MapFit.rect(showing: [one], in: CGSize(width: 400, height: 400)))
        #expect(abs(rect.width / MKMapPointsPerMeterAtLatitude(60) - 400) < 1)
        #expect(MapFit.rect(showing: [], in: CGSize(width: 1, height: 1)) == nil)
    }
}

func makePharmacy(_ id: String, _ coordinates: Coordinates = Coordinates(latitude: 60, longitude: 25)!) -> Pharmacy {
    Pharmacy(id: id, name: "Pharmacy \(id)", street: nil, postcode: nil, city: nil, coordinates: coordinates)
}
