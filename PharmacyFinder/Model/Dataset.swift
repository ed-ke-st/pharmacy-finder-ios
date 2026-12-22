import Foundation

struct Pharmacy: Equatable, Identifiable, Sendable {
    let id: String
    let name: String?
    let street: String?
    let postcode: String?
    let city: String?
    let coordinates: Coordinates
}

struct Place: Equatable, Identifiable, Sendable {
    let id: String
    let name: String
    let municipality: String
    let coordinates: Coordinates
    /// Every name this place answers to, ready to compare with what someone types.
    let searchNames: [String]

    var label: String { Self.label(name: name, municipality: municipality) }

    static func label(name: String, municipality: String) -> String {
        name == municipality ? name : "\(name), \(municipality)"
    }
}

/// Everything the app ships with.
struct AppData: Sendable {
    let pharmacies: [Pharmacy]
    /// Nil when the place list could not be read. Finding by location still works.
    let places: [Place]?
    let snapshotDate: Date
}

enum DatasetError: Error {
    case missingFile, unknownVersion, missingSnapshotDate
}

extension AppData {
    /// Reads the bundled files. `@concurrent` keeps the work off the main thread.
    @concurrent static func loadFromBundle() async throws -> AppData {
        func contents(_ name: String) throws -> Data {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json")
            else { throw DatasetError.missingFile }
            return try Data(contentsOf: url)
        }
        return try AppData(
            pharmacyFile: contents("pharmacies.v1"),
            placeFile: try? contents("places.v1")
        )
    }

    init(pharmacyFile: Data, placeFile: Data?) throws {
        let file = try DatasetFile<Pharmacy>(json: pharmacyFile)
        guard let date = file.snapshotDate.flatMap({ try? Date($0, strategy: .iso8601.year().month().day()) })
        else { throw DatasetError.missingSnapshotDate }
        self.init(
            pharmacies: file.records,
            places: placeFile.flatMap { try? DatasetFile<Place>(json: $0).records },
            snapshotDate: date
        )
    }
}

/// A dataset file, without its bad or repeated records. Throws if the file itself is wrong.
struct DatasetFile<Record: Decodable & Identifiable>: Decodable {
    let snapshotDate: String?
    let records: [Record]

    init(json: Data) throws {
        self = try JSONDecoder().decode(Self.self, from: json)
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        guard try container.decode(Int.self, forKey: .schemaVersion) == 1
        else { throw DatasetError.unknownVersion }
        snapshotDate = container.text(.snapshotDate)

        var seen = Set<Record.ID>()
        records = try container.decode([Lossy<Record>].self, forKey: .records)
            .compactMap(\.value)
            .filter { seen.insert($0.id).inserted }
    }

    private enum Keys: CodingKey { case schemaVersion, snapshotDate, records }
}

/// Lets one bad record fail without failing the whole file.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) {
        value = try? Value(from: decoder)
    }
}

extension Pharmacy: Decodable {
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        id = try container.requiredText(.id)
        name = container.text(.name)
        street = container.text(.street)
        postcode = container.text(.postcode)
        city = container.text(.city)
        coordinates = try Coordinates(from: decoder)
    }

    private enum Keys: CodingKey { case id, name, street, postcode, city }
}

extension Place: Decodable {
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        id = try container.requiredText(.id)
        name = try container.requiredText(.name)
        municipality = container.text(.municipality) ?? name
        coordinates = try Coordinates(from: decoder)
        let otherNames = (try? container.decode([String].self, forKey: .otherNames)) ?? []
        let label = Self.label(name: name, municipality: municipality)
        searchNames = ([label, name] + otherNames).map(foldedForSearch)
    }

    private enum Keys: CodingKey { case id, name, municipality, otherNames }
}

extension Coordinates: Decodable {
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        let latitude = try container.decode(Double.self, forKey: .latitude)
        let longitude = try container.decode(Double.self, forKey: .longitude)
        guard let valid = Coordinates(latitude: latitude, longitude: longitude) else {
            throw DecodingError.dataCorruptedError(
                forKey: .latitude, in: container, debugDescription: "Impossible coordinates")
        }
        self = valid
    }

    private enum Keys: CodingKey { case latitude, longitude }
}

private extension KeyedDecodingContainer {
    /// Trimmed text, or nil when it is missing, blank or not text.
    func text(_ key: Key) -> String? {
        let trimmed = (try? decode(String.self, forKey: key))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    func requiredText(_ key: Key) throws -> String {
        guard let text = text(key) else {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: self, debugDescription: "Missing text")
        }
        return text
    }
}
