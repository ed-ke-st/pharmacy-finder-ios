# Working on this repository

A native SwiftUI app with no package dependencies. Read `README.md` and `docs/decisions/` first.

- Never send, log or store the user's location. Do not add analytics or third-party requests. Apple's map is the one exception (ADR 003).
- Accessibility comes first. Read `docs/accessibility.md` before changing focus, announcements, motion or the map.
- Keep Apple's map credit visible, and never covered by a panel.
- Ask for location only when the user presses the button.
- Do not show opening hours, stock or travel time without a reliable source.
- Do not edit the files in `PharmacyFinder/Data/` by hand. Copy them from the web app, which builds them.
- Show missing data as missing. Never invent a name or an address.
- Keep `PharmacyFinderTests/behavior.v1.json` the same as the web copy.
- Put visible text in `Strings.swift`, and colours in the asset catalogue.
- Justify each new dependency. Do not weaken a test to make it pass.
- Before you call work done, run all the tests and report what actually ran.
