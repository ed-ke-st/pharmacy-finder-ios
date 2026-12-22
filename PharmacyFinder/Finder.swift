import Observation

/// Where distances are measured from.
enum Origin: Equatable {
    case device(LocationFix)
    case place(Place)

    var coordinates: Coordinates {
        switch self {
        case .device(let fix): fix.coordinates
        case .place(let place): place.coordinates
        }
    }

    /// Nil for a place, which is measured from its centre.
    var accuracy: Double? {
        if case .device(let fix) = self { fix.accuracy } else { nil }
    }
}

/// The app's state and the actions that change it. Views read it and SwiftUI redraws them.
@MainActor
@Observable
final class Finder {
    enum DataState {
        case loading, failed
        case ready(AppData)
    }

    static let resultCount = 4

    private(set) var data = DataState.loading
    /// Where we last measured from. Stays while a new location is being found.
    private(set) var origin: Origin?
    /// Nearest first.
    private(set) var results: [RankedPharmacy] = []
    /// The result whose details are showing, if any.
    private(set) var openID: String?
    private(set) var isLocating = false
    private(set) var problem: LocationProblem?
    /// Goes up with each answer, so views can react even when the answer is the same.
    private(set) var answerCount = 0

    private let loadData: () async throws -> AppData
    private let location: any LocationProvider
    /// Choosing a place while a location request is running must win over the late answer.
    private var latestSearch = 0

    init(
        loadData: @escaping () async throws -> AppData = AppData.loadFromBundle,
        location: (any LocationProvider)? = nil
    ) {
        self.loadData = loadData
        self.location = location ?? CoreLocationProvider()
    }

    var loaded: AppData? {
        if case .ready(let data) = data { data } else { nil }
    }

    func load() async {
        data = .loading
        do {
            data = .ready(try await loadData())
        } catch {
            data = .failed
        }
    }

    func locate() async {
        guard !isLocating else { return }
        latestSearch += 1
        let search = latestSearch
        isLocating = true
        problem = nil
        do {
            let fix = try await location.currentLocation()
            if search == latestSearch { show(.device(fix)) }
        } catch {
            guard search == latestSearch else { return }
            isLocating = false
            problem = error
        }
    }

    func choose(_ place: Place) {
        latestSearch += 1
        show(.place(place))
    }

    /// Opens one result and folds the others, or folds it if it was already open.
    func toggle(_ id: String) {
        openID = openID == id ? nil : id
    }

    func open(_ id: String) {
        openID = id
    }

    private func show(_ origin: Origin) {
        self.origin = origin
        results = findNearest(
            from: origin.coordinates, in: loaded?.pharmacies ?? [], count: Self.resultCount)
        openID = results.first?.id
        isLocating = false
        problem = nil
        answerCount += 1
    }
}
