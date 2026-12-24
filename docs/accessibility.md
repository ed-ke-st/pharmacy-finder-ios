# Accessibility

The target is WCAG 2.2 level AA, as in the web app. We checked against it as described here, but this is not a formal audit or a claim of conformance.

## Checked on 2026-12-22, in the simulator

| Area | How | Result |
| --- | --- | --- |
| Automated audit | Apple's accessibility audit on the start and results screens, in light mode, dark mode and the largest text size. Run on an iPhone 18 Pro and an iPad mini (iOS 27.3), and an iPhone SE (iOS 17.5) | No findings, apart from the exceptions below. |
| Contrast | Calculated for each colour pair, light and dark | Text is at least 6.1:1. The search field and zoom button borders are at least 3.5:1. |
| Text size | Apple's text size and clipping checks, and screenshots at the largest size | Nothing cut off. The largest-size screenshots are from the iPhone 18 Pro and iPhone SE. |
| Zoom buttons | Screen test: the pins move together and apart | Work on all three devices. |
| Landscape | Looked at on an iPhone SE | The panel sits beside the map, and the search stays in view. |
| Refused location | Screen test with the system's own question | The app explains how to turn location on, and search still works. |

On 2026-12-23 the audits were run again, after a change to how they are run. All of them passed on an iPhone 18 Pro. On an iPad Air, light mode, dark mode and the largest text size passed. The largest text size needed a second try, because the Mac slept during the first. The iPhone SE was not run again.

## What the audit skips

- The small "Legal" link that Apple draws on every map. The app cannot change its size.
- Contrast for text that runs off the screen or under the home bar, because the audit compares pixels. In the results this is the data note, which the start screen's audit covers.
- The town names that Apple draws on the map. The audit reports them as text that is not available to VoiceOver, so on the start screen that one check runs with the map taken away. It still covers all of the app's own text. The results screen keeps its map for every check.

## Choices worth knowing

- The list holds everything the map shows, so the pins are hidden from VoiceOver.
- After a search, VoiceOver moves to the answer. If someone is typing when their location arrives, focus stays put and the answer is announced instead.
- Any warning about the answer is part of what is read out. Distances are read with full units, such as "80 metres".
- At the largest text sizes, the answer comes before the map and everything scrolls together.
- The map can be moved without dragging: tap a spot to centre it, and use the zoom buttons.
- The nearest pin pulses for 4.8 seconds. WCAG 2.2.2 asks for a pause control on anything that moves for more than five. With Reduce Motion on, the code turns off the pulse, slides and flights.
- Voice Control accepts the words on each button, even where VoiceOver reads a longer label.

## Still needs a person

Edward tried the app on an iPad on 2026-12-24, and it worked as expected. That was ordinary use, not an accessibility check. No one has used VoiceOver, Voice Control or a real iPhone with this app yet.

1. **VoiceOver.** Find a pharmacy by location and by town. Is each answer read once, with its warning? Does focus land on the answer?
2. **The location question.** Allow it, refuse it and ignore it with VoiceOver on. Is the outcome announced?
3. **Voice Control.** Say "Tap My location", "Tap Zoom in" and "Tap Directions in Google Maps".
4. **Reduce Motion.** Turn it on and check that the map jumps instead of flying and the pin stays still.
5. **A real iPhone.** Is the location found outdoors and indoors? Does the map move smoothly?
