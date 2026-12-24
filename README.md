# Nearest pharmacy in Finland (iOS)

[![CI](https://github.com/ed-ke-st/pharmacy-finder-ios/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ed-ke-st/pharmacy-finder-ios/actions/workflows/ci.yml)
A native SwiftUI app that finds the pharmacy closest to you in Finland, including Åland. Use your current location, or search for a town or district. It is the iOS version of [pharmacy-finder-web](https://github.com/ed-ke-st/pharmacy-finder-web).

| Start | Result | Dark mode | Largest text |
| --- | --- | --- | --- |
| ![Start screen with a map of Finland and a round location button](docs/screenshots/start.png) | ![The nearest pharmacy to Helsinki Central Station, with three more](docs/screenshots/result.png) | ![The same result in dark mode](docs/screenshots/result-dark.png) | ![The same result at the largest text size](docs/screenshots/largest-text.png) |

## Run it

You need Xcode 27. The app runs on iOS 17 and later, on iPhone and iPad. There are no packages to install.

1. Open `PharmacyFinder.xcodeproj`.
2. Choose a simulator and press Run.
3. In the simulator, choose Features > Location > Custom Location, and enter a place in Finland, such as 60.1719, 24.9414.

To run it on your own iPhone, first choose your team under Signing & Capabilities.

## Check it

```sh
xcodebuild test -project PharmacyFinder.xcodeproj -scheme PharmacyFinder \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

- **Unit tests** cover distance, ties, bad data, place search, permission, time limits and map fitting. `behavior.v1.json` holds the cases shared with the web app.
- **Screen tests** use the real permission question with a simulated location, and run Apple's accessibility audit in light mode, dark mode and the largest text size. A fourth audit, of text scaling, runs out of time on GitHub's machines, so run it on a Mac.

CI runs unit tests, functional screen tests and each of the three accessibility audits in separate XCTest invocations on one simulated iPhone 17 Pro with iOS 26.5, on a machine that is new for each run. Every group must pass the required `test` check. It uses Xcode 26.6 for now, because GitHub's Xcode 27 machines [overload once a simulator starts](https://github.com/actions/runner-images/issues/15553). The workflow retains XCTest result bundles and logs for investigating failures.

### Test status on 24 December 2026

The badge above may show "failing". Many runs end before any test begins, because GitHub [has no free Mac](https://github.com/actions/runner-images/issues/15291). When a Mac was free, GitHub's runs also found real problems in our accessibility audits, though none in the app:

- **Town names on the map.** The light and dark audits flagged text on the start screen, most likely the names that Apple draws on the map. That one check now runs without the map.
- **Dark mode that stayed light.** GitHub's simulator ignores the system's dark mode switch, so the dark audit had been checking a light screen. The test now starts the app in dark mode, and fails if the screen is light.

On a Mac, all 35 unit tests, 4 functional screen tests and 4 accessibility audits pass on a simulated iPhone 18 Pro with iOS 27.3. [Pull request 7](https://github.com/ed-ke-st/pharmacy-finder-ios/pull/7) has the fixes and their GitHub results.

This is a demonstration, so we do not keep asking GitHub for more attempts. For an app going into production, we would wait for every test to pass there before considering a release.

## How it works

The pharmacy list ships inside the app as a dated snapshot. The app asks for your location only when you press the button, uses it once and works out the distances on the device. There is no backend, account or analytics. The nearest pharmacy and the next three appear as pins. Press a pin or a name to open its details, and the others fold away. "Directions in Google Maps" sends the pharmacy's position only.

The map comes from Apple. Your exact location is never sent by the app, but Apple can tell roughly which area is on screen.

Distances are straight lines, using the same formula as the web app. The reasons behind the main choices are in [docs/decisions](docs/decisions).

A short tour of the code:

| File | What it holds |
| --- | --- |
| `Finder.swift` | The app's state, and what happens when you search |
| `Model/` | Distance, place search, data loading and map fitting |
| `Location/LocationProvider.swift` | Permission, and one location with a time limit |
| `Views/FinderScreen.swift` | The layouts for phone, iPad or landscape, and very large text |
| `Views/PharmacyMap.swift` | The map, pins, pulse and zoom buttons |

## Known limits

- **The data source is good enough for a demonstration, but a production app would need further investigation.** The list has 811 pharmacies, and the Association of Finnish Pharmacies [counted 828](https://www.apteekkariliitto.fi/apteekkariliitto/apteekkitieto/) at the start of 2026. [ADR 001](docs/decisions/001-pharmacy-data.md) lists what to do first.
- When the nearest result is more than 10 km away, the app links to the official directory.
- Most positions come from street addresses, so they can be some tens of metres from the door.
- The app does not show opening hours, stock or travel time.
- The text is in English only. It is all in `Strings.swift`, ready for Finnish and Swedish.
- Edward tried the app on an iPad, and it worked as expected. On iPhone it has only run in the simulator, and no one has used it with VoiceOver. [docs/accessibility.md](docs/accessibility.md) lists what was checked and what still needs a person.

## How AI was used

Claude wrote most of the code, tests and documentation, using the web app as the specification. Codex made exact town names come first in the search, made the app reject outdated locations, and split the GitHub tests into groups. Edward Stewart directed the design: a full-screen map, a round button that shrinks, a softly pulsing nearest pin, and results that fold. Edward also supplied the pharmacy pin, accepted the data source for this project and asked for accessibility to come first.

## Licences

The code is under the [MIT licence](LICENSE). The bundled data has its own terms:

- `pharmacies.v1.json` combines the [Suomi.fi Finnish Service Catalogue](https://www.avoindata.fi/data/en_GB/dataset/palvelutietovaranto) (CC0 1.0) with data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The combined file is under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/).
- `places.v1.json` is adapted from [GeoNames](https://www.geonames.org/), under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
