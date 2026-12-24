import SwiftUI

@main
struct PharmacyFinderApp: App {
    @State private var finder = Finder()

    var body: some Scene {
        WindowGroup {
            FinderScreen(finder: finder)
                #if DEBUG
                    // GitHub's simulator ignores the system's dark mode switch, so the dark audit asks for it here.
                    .preferredColorScheme(ProcessInfo.processInfo.arguments.contains("-dark") ? .dark : nil)
                #endif
        }
    }
}
