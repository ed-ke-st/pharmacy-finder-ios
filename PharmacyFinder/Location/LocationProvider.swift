import CoreLocation

struct LocationFix: Equatable, Sendable {
    let coordinates: Coordinates
    /// Radius in metres that the device expects to be within.
    let accuracy: Double
}

enum LocationProblem: Error, CaseIterable {
    case denied, restricted, unavailable, timeout
}

/// Finds the device once. Tests use a stand-in.
@MainActor
protocol LocationProvider {
    func currentLocation() async throws(LocationProblem) -> LocationFix
}

/// Turns Core Location's delegate callbacks into a single answer.
///
/// 1. `currentLocation()` stores a continuation, which is the paused caller.
/// 2. It asks for permission if nobody has been asked yet, then for one location.
/// 3. The first callback, or the time limit, calls `finish`, which resumes the caller.
@MainActor
final class CoreLocationProvider: NSObject, LocationProvider {
    /// A fix from the last minute is fresh enough to pick a pharmacy.
    private static let maximumAge: TimeInterval = 60

    private let manager: CLLocationManager
    private let timeLimit: Duration
    private var waiting: CheckedContinuation<Result<LocationFix, LocationProblem>, Never>?
    private var timer: Task<Void, Never>?

    init(manager: CLLocationManager = CLLocationManager(), timeLimit: Duration = .seconds(15)) {
        self.manager = manager
        self.timeLimit = timeLimit
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.delegate = self
    }

    func currentLocation() async throws(LocationProblem) -> LocationFix {
        // An earlier request may still be running if the person chose a place and then came back.
        finish(.failure(.unavailable))
        let result = await withCheckedContinuation { continuation in
            waiting = continuation
            checkPermission()
        }
        return try result.get()
    }

    private func checkPermission() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied: finish(.failure(.denied))
        case .restricted: finish(.failure(.restricted))
        default: requestFix()
        }
    }

    /// The time limit starts here, so reading the permission question does not use it up.
    private func requestFix() {
        guard timer == nil else { return }
        if let recent = manager.location, isFresh(recent) {
            accept(recent)
            return
        }
        timer = Task { [timeLimit] in
            try? await Task.sleep(for: timeLimit)
            if !Task.isCancelled { finish(.failure(.timeout)) }
        }
        manager.requestLocation()
    }

    private func isFresh(_ location: CLLocation) -> Bool {
        let age = -location.timestamp.timeIntervalSinceNow
        return age >= 0 && age < Self.maximumAge
    }

    private func accept(_ location: CLLocation) {
        // Core Location marks a fix it does not trust with a negative accuracy.
        guard isFresh(location), location.horizontalAccuracy.isFinite, location.horizontalAccuracy >= 0,
            let coordinates = Coordinates(
                latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        else {
            finish(.failure(.unavailable))
            return
        }
        finish(.success(LocationFix(coordinates: coordinates, accuracy: location.horizontalAccuracy)))
    }

    /// A continuation must be resumed exactly once, so it is cleared first.
    private func finish(_ result: Result<LocationFix, LocationProblem>) {
        timer?.cancel()
        timer = nil
        let caller = waiting
        waiting = nil
        caller?.resume(returning: result)
    }
}

/// Core Location calls back on the thread that made the manager, which is the main one.
extension CoreLocationProvider: @MainActor CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // Also called once at launch, when nobody is waiting.
        guard waiting != nil, manager.authorizationStatus != .notDetermined else { return }
        checkPermission()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard waiting != nil, let latest = locations.last else { return }
        accept(latest)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        guard waiting != nil else { return }
        finish(.failure((error as? CLError)?.code == .denied ? .denied : .unavailable))
    }
}
