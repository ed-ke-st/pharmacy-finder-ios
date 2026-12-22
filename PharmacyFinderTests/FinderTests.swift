import Foundation
import Testing

@testable import PharmacyFinder

/// Answers only when the test says so.
@MainActor
private final class StubLocation: LocationProvider {
    private var waiting: [CheckedContinuation<Result<LocationFix, LocationProblem>, Never>] = []
    var requestCount = 0

    func currentLocation() async throws(LocationProblem) -> LocationFix {
        requestCount += 1
        return try await withCheckedContinuation { waiting.append($0) }.get()
    }

    func answer(_ result: Result<LocationFix, LocationProblem>) async {
        while waiting.isEmpty { await Task.yield() }
        waiting.removeFirst().resume(returning: result)
    }
}

@MainActor
@Suite struct FinderTests {
    private let location = StubLocation()
    private let finder: Finder
    private let here = LocationFix(coordinates: Coordinates(latitude: 60, longitude: 25)!, accuracy: 20)
    private let north = Place(
        id: "n", name: "North", municipality: "North",
        coordinates: Coordinates(latitude: 65, longitude: 25)!, searchNames: ["north"])

    init() async {
        let pharmacies = [60.1, 60.2, 60.3, 60.4, 64.9].map {
            makePharmacy("\($0)", Coordinates(latitude: $0, longitude: 25)!)
        }
        let data = AppData(pharmacies: pharmacies, places: [], snapshotDate: .now)
        finder = Finder(loadData: { data }, location: location)
        await finder.load()
    }

    private func locate(_ result: Result<LocationFix, LocationProblem>) async {
        async let request: Void = finder.locate()
        await location.answer(result)
        await request
    }

    @Test func asksForLocationOnlyWhenTold() async {
        #expect(location.requestCount == 0)
        await locate(.success(here))
        #expect(location.requestCount == 1)
    }

    @Test func opensTheNearestOfFour() async {
        await locate(.success(here))
        #expect(finder.results.map(\.id) == ["60.1", "60.2", "60.3", "60.4"])
        #expect(finder.openID == "60.1")
        #expect(!finder.isLocating)
    }

    @Test func ignoresALocationThatArrivesAfterAPlaceWasChosen() async {
        async let request: Void = finder.locate()
        while location.requestCount == 0 { await Task.yield() }
        finder.choose(north)
        await location.answer(.success(here))
        await request
        #expect(finder.origin == .place(north))
        #expect(finder.answerCount == 1)
    }

    @Test func ignoresAFailureThatArrivesAfterAPlaceWasChosen() async {
        async let request: Void = finder.locate()
        while location.requestCount == 0 { await Task.yield() }
        finder.choose(north)
        await location.answer(.failure(.timeout))
        await request
        #expect(finder.problem == nil)
    }

    @Test func keepsResultsWhenASecondRequestFails() async {
        await locate(.success(here))
        await locate(.failure(.denied))
        #expect(finder.problem == .denied)
        #expect(finder.results.count == 4)
        finder.choose(north)
        #expect(finder.problem == nil)
    }

    @Test func opensOneAtATimeAndFoldsOnASecondPress() async {
        await locate(.success(here))
        finder.toggle("60.3")
        #expect(finder.openID == "60.3")
        finder.toggle("60.3")
        #expect(finder.openID == nil)
        finder.choose(north)
        #expect(finder.openID == "64.9")
    }

    @Test func recoversFromAFailedLoad() async {
        var attempts = 0
        let finder = Finder(
            loadData: {
                attempts += 1
                if attempts == 1 { throw DatasetError.missingFile }
                return AppData(pharmacies: [], places: nil, snapshotDate: .now)
            }, location: location)
        await finder.load()
        #expect(finder.loaded == nil)
        await finder.load()
        #expect(finder.loaded != nil)
    }

    @Test func theSpokenAnswerIncludesItsDoubts() {
        let near = [100.0, 150].map { RankedPharmacy(pharmacy: makePharmacy("x"), distance: $0) }
        let rough = Origin.device(LocationFix(coordinates: here.coordinates, accuracy: 500))
        #expect(answerSummary(origin: .device(here), results: [near[0]]) == "Nearest pharmacy: Pharmacy x, 100 metres.")
        #expect(answerSummary(origin: rough, results: near).contains("only accurate to about 500 metres"))
        let far = [RankedPharmacy(pharmacy: makePharmacy("x"), distance: 34_000)]
        #expect(answerSummary(origin: .place(north), results: far).contains("a long way"))
    }
}
