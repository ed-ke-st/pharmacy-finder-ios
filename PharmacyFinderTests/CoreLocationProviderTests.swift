import CoreLocation
import Testing

@testable import PharmacyFinder

/// A Core Location manager whose permission and answers the test controls.
private final class StubManager: CLLocationManager {
    var status = CLAuthorizationStatus.authorizedWhenInUse
    var statusAfterAsking = CLAuthorizationStatus.authorizedWhenInUse
    var fix: CLLocation?
    var failure: CLError?
    var recent: CLLocation?
    var permissionRequests = 0
    var locationRequests = 0

    override var authorizationStatus: CLAuthorizationStatus { status }
    override var location: CLLocation? { recent }

    override func requestWhenInUseAuthorization() {
        permissionRequests += 1
        status = statusAfterAsking
        delegate?.locationManagerDidChangeAuthorization?(self)
    }

    override func requestLocation() {
        locationRequests += 1
        if let fix { delegate?.locationManager?(self, didUpdateLocations: [fix]) }
        if let failure { delegate?.locationManager?(self, didFailWithError: failure) }
    }
}

@MainActor
@Suite struct CoreLocationProviderTests {
    private let manager = StubManager()

    private func fix(accuracy: Double = 30, age: TimeInterval = 0, latitude: Double = 60) -> CLLocation {
        CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: 25), altitude: 0,
            horizontalAccuracy: accuracy, verticalAccuracy: 0, timestamp: .now.addingTimeInterval(-age))
    }

    private func problem(timeLimit: Duration = .seconds(15)) async -> LocationProblem? {
        do {
            _ = try await CoreLocationProvider(manager: manager, timeLimit: timeLimit).currentLocation()
            return nil
        } catch { return error }
    }

    @Test func asksForPermissionThenReturnsTheFix() async throws {
        manager.status = .notDetermined
        manager.fix = fix()
        let provider = CoreLocationProvider(manager: manager)
        #expect(manager.permissionRequests == 0)
        let found = try await provider.currentLocation()
        #expect(found == LocationFix(coordinates: Coordinates(latitude: 60, longitude: 25)!, accuracy: 30))
        #expect(manager.permissionRequests == 1 && manager.locationRequests == 1)
    }

    @Test func reportsARefusal() async {
        manager.status = .notDetermined
        manager.statusAfterAsking = .denied
        #expect(await problem() == .denied)
        manager.status = .restricted
        #expect(await problem() == .restricted)
        #expect(manager.locationRequests == 0)
    }

    @Test func reportsAFailure() async {
        manager.failure = CLError(.locationUnknown)
        #expect(await problem() == .unavailable)
        manager.failure = CLError(.denied)
        #expect(await problem() == .denied)
    }

    @Test func givesUpAfterTheTimeLimit() async {
        #expect(await problem(timeLimit: .milliseconds(20)) == .timeout)
    }

    @Test func refusesAnUntrustedFix() async {
        manager.fix = fix(accuracy: -1)
        #expect(await problem() == .unavailable)
        manager.fix = fix(latitude: 200)
        #expect(await problem() == .unavailable)
    }

    @Test func reusesARecentFixButNotAnOldOne() async {
        manager.recent = fix(age: 30)
        #expect(await problem() == nil)
        #expect(manager.locationRequests == 0)
        manager.recent = fix(age: 90)
        manager.fix = fix()
        #expect(await problem() == nil)
        #expect(manager.locationRequests == 1)
    }

    @Test func refusesAStaleDelegateFix() async {
        manager.fix = fix(age: 90)
        #expect(await problem() == .unavailable)
        #expect(manager.locationRequests == 1)
    }

    @Test func aNewRequestEndsTheOldOne() async {
        let provider = CoreLocationProvider(manager: manager)
        let first = Task { () -> LocationProblem? in
            do { _ = try await provider.currentLocation(); return nil } catch { return error as? LocationProblem }
        }
        while manager.locationRequests == 0 { await Task.yield() }
        manager.fix = fix()
        _ = try? await provider.currentLocation()
        #expect(await first.value == .unavailable)
    }
}
