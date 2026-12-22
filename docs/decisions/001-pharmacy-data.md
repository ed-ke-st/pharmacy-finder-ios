# ADR 001: Ship the same pharmacy list as the web app

Status: accepted by Edward Stewart for this project, 2026-12-22. A production app would need further investigation, described below.

**Context.** The app needs every pharmacy in Finland, with a position and the right to redistribute it. The [web app](https://github.com/ed-ke-st/pharmacy-finder-web) already compared the sources and builds a dated list from them.

**Decision.** Bundle exact copies of the web app's two data files. The pharmacy list combines the Suomi.fi service catalogue, where the Association of Finnish Pharmacies publishes its members, with OpenStreetMap for university pharmacies and missing positions. The [web app's ADR 001](https://github.com/ed-ke-st/pharmacy-finder-web/blob/main/docs/decisions/001-pharmacy-data.md) explains the comparison.

**Consequences.** Both apps give the same answers, and this one needs no network to find a pharmacy. New data needs an app update. The pharmacy file is under the ODbL, because it includes OpenStreetMap data.

**Before production.** This source is good enough for a demonstration. For a real product, the data would need more work:

- Explain the gap between the 811 pharmacies here and the association's count of 828, ideally with the association or the medicines agency, Fimea.
- Check positions against a second source.
- Deliver updates without an app release, and decide how quickly openings, closures and moves must appear.
- Find a reliable live source before showing opening hours.
