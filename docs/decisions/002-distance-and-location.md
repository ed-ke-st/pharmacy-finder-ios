# ADR 002: Straight-line distance, worked out on the device

Status: accepted, 2026-12-22

**Context.** The two apps must agree on which pharmacy is nearest. Core Location has its own distance function, but it models the Earth differently from the web app.

**Decision.** Use the web app's haversine formula and Earth radius, and run the same shared test cases. Compare unrounded distances, and break exact ties by id.

Location is requested once, on a button press. The 15 second limit starts after the permission question is answered. A fix from the last minute is reused. If the user picks a place while a request is running, the late answer is ignored.

Each distance can be off by the accuracy radius. When the gap between the first two results is under twice that radius, the app says another pharmacy may be closer. This also covers people who share only their approximate location.

**Consequences.** Rivers, lakes and islands can make the straight-line winner a longer trip. The next three pharmacies are listed so that people can judge.
