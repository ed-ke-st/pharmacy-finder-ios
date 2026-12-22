# ADR 004: SwiftUI with one observable model and no packages

Status: accepted, 2026-12-22

**Context.** The app is one screen over a small fixed list. Checking 811 distances is instant.

**Decision.**

- `Finder` holds the state and the actions. Views read it, and SwiftUI redraws them when it changes.
- Plain functions and structs do the distance, search, parsing and map fitting, so tests need no screen.
- `LocationProvider` is a small protocol. The real one wraps Core Location's callbacks into one `async` call, and tests use a stand-in.
- iOS 17 is the minimum, because the SwiftUI map and `@Observable` start there.
- Swift 6 mode checks for data races, and warnings stop the build.

**Consequences.** There is nothing to install and no lock file. Screen tests use the real permission question and a simulated location, so the app contains no test-only code.
