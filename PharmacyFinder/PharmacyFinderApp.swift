import SwiftUI

@main
struct PharmacyFinderApp: App {
    @State private var finder = Finder()

    var body: some Scene {
        WindowGroup {
            FinderScreen(finder: finder)
        }
    }
}
