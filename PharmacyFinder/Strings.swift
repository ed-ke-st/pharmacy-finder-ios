import Foundation

/// All visible text lives here, so Finnish and Swedish can be added with a string catalogue.
enum Strings {
    static let title = String(localized: "Find your nearest pharmacy")
    static let intro = String(
        localized: "Covers Finland, including Åland. Your exact location is never stored or sent.")
    static let useLocation = String(localized: "Use my location")
    static let useLocationShort = String(localized: "My location")
    static let locating = String(localized: "Finding your location…")
    static let orPlace = String(localized: "Or search for a town or district")
    static let placeShort = String(localized: "Town or district")
    static let placeEmpty = String(localized: "Type a town or district first.")
    static let placeHint = String(localized: "For example Kallio, Oulu or Åbo")
    static let clearSearch = String(localized: "Clear search text")
    static let placesFailed = String(
        localized: "Town search is not available right now. Close the app and open it to try again.")
    static let noPlaces = String(localized: "No matching place. Try the nearest larger town.")
    static func placeMatches(shown: Int, total: Int) -> String {
        if total > shown { return String(localized: "Showing \(shown) of \(total) matches") }
        return total == 1 ? String(localized: "1 match") : String(localized: "\(total) matches")
    }

    static let loading = String(localized: "Loading the pharmacy list…")
    static let loadFailed = String(localized: "The pharmacy list could not be loaded.")
    static let retry = String(localized: "Try again")
    static let empty = String(
        localized: "The pharmacy list is empty, so there is nothing to show.")

    static func explain(_ problem: LocationProblem) -> String {
        switch problem {
        case .denied:
            String(localized: "Location access is off for this app. Search for a place, or allow location in Settings and try again.")
        case .restricted:
            String(localized: "This device does not allow apps to use its location. Search for a place instead.")
        case .unavailable:
            String(localized: "Your device could not find its location. Try again, or search for a place.")
        case .timeout:
            String(localized: "Finding your location took too long. Try again, or search for a place.")
        }
    }
    static let openSettings = String(localized: "Open Settings")

    static let nearestToYou = String(localized: "Nearest to you")
    static func nearestTo(_ place: String) -> String {
        String(localized: "Nearest to the centre of \(place)")
    }
    static func announce(_ name: String, _ distance: String) -> String {
        String(localized: "Nearest pharmacy: \(name), \(distance).")
    }
    static let expanded = String(localized: "Expanded")
    static let collapsed = String(localized: "Collapsed")
    static let unnamed = String(localized: "Pharmacy (name not recorded)")
    static let noAddress = String(localized: "Street address not recorded")
    static let straightLine = String(
        localized: "Straight-line distance. The trip itself will be longer.")
    static let directions = String(localized: "Directions in Google Maps")
    static func directions(to name: String) -> String {
        String(localized: "Directions in Google Maps to \(name)")
    }
    static let leavesApp = String(localized: "Opens outside this app")
    static func accuracy(_ radius: String) -> String {
        String(localized: "Your location is accurate to about \(radius).")
    }
    static func tooClose(_ radius: String) -> String {
        String(localized: "Your location is only accurate to about \(radius), so one of the pharmacies below may be closer.")
    }
    static let farAway = String(
        localized: "That is a long way. A closer pharmacy may be missing from our data.")
    static let farAwayAbroad = String(
        localized: "If you are outside Finland, this app cannot find pharmacies near you.")
    static let officialSearch = String(localized: "Check the Apteekki.fi pharmacy search")
    static let hours = String(localized: "Check opening hours with the pharmacy before you go.")

    static let map = String(localized: "Map of pharmacies")
    static let zoomIn = String(localized: "Zoom in")
    static let zoomOut = String(localized: "Zoom out")
    static let about = String(localized: "About the data and your privacy")
    static func dataNote(_ date: String) -> String {
        String(localized: "Pharmacy list from \(date). A few pharmacies may be missing or may have moved since.")
    }
    static let mapPrivacy = String(
        localized: "Drag the map to move it, or tap a spot to centre it there. Distances are worked out on your device. The map comes from Apple Maps, so Apple can tell roughly which area you are viewing.")
    static let oldData = String(
        localized: "This copy is more than three months old, so recent changes are not included.")
    static let catalogueCredit = String(localized: "Pharmacies: Suomi.fi Service Catalogue")
    static let osmCredit = String(localized: "© OpenStreetMap contributors")
    static let placesCredit = String(localized: "Places: adapted from GeoNames")
    static let placesLicense = String(localized: "CC BY 4.0")
}
