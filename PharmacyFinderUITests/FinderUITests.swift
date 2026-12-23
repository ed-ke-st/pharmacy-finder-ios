import CoreLocation
import XCTest

/// Drives the real app with a simulated location and the system's own permission question.
@MainActor
final class FinderUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.resetAuthorizationStatus(for: .location)
        XCUIDevice.shared.appearance = .light
        XCUIDevice.shared.orientation = .portrait
        // Helsinki Central Station.
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 60.1719, longitude: 24.9414))
    }

    private var answer: XCUIElement { app.staticTexts["answer"] }
    /// What VoiceOver says after the heading.
    private var answerText: String { answer.value as? String ?? "" }
    /// Full-size pins, apart from the nearest one, whose pulse makes it measure taller.
    private var largePins: Int { pins.filter { (50...60).contains($0.height) }.count }
    /// How far apart the outermost pins are, from left to right.
    private var pinSpread: CGFloat { (pins.map(\.midX).max() ?? 0) - (pins.map(\.midX).min() ?? 0) }
    private var pins: [CGRect] {
        app.buttons.matching(NSPredicate(format: "label == 'Pin'")).allElementsBoundByIndex.map(\.frame)
    }

    private func waitUntil(_ goal: String, _ isMet: () -> Bool) {
        let end = Date.now + 10
        while !isMet() {
            if Date.now > end { return XCTFail("Did not happen: \(goal)") }
            Thread.sleep(forTimeInterval: 0.3)
        }
    }

    private var place: XCUIElement { app.textFields["place"] }

    private func answerPermission(_ button: String) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let choice = springboard.buttons[button]
        XCTAssertTrue(choice.waitForExistence(timeout: 10))
        choice.tap()
    }

    private func search(_ text: String) {
        XCTAssertTrue(place.waitForExistence(timeout: 10))
        // With large text the field starts below the screen. Left to itself, tap() scrolls and taps at once,
        // and iOS takes a tap on a moving page as "stop scrolling".
        if place.frame.maxY > app.windows.firstMatch.frame.maxY {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 2)
        }
        place.tap()
        place.typeText(text)
    }

    /// Typing "\n" straight after the text is not reliable: it can arrive while the test is still typing,
    /// and the rest of the typing then brings the keyboard back.
    private func pressSearchKey() {
        // iOS 17 spells the key's identifier "Search", and iOS 27 "search".
        let key = app.keyboards.buttons.matching(NSPredicate(format: "identifier ==[c] 'search'")).firstMatch
        let isOnScreen = { key.exists && self.app.windows.firstMatch.frame.contains(key.frame) }
        // With a hardware keyboard connected, an iPhone only shows the keys once the test has typed something,
        // and an iPad never does. There, Return on the hardware keyboard does the same.
        let end = Date.now + 5
        while !isOnScreen() && Date.now < end { Thread.sleep(forTimeInterval: 0.3) }
        if isOnScreen() { key.tap() } else { app.typeText("\n") }
    }

    func testFindsTheNearestByLocationAndFoldsTheOthers() {
        app.launch()
        app.buttons["locate"].tap()
        answerPermission("Allow While Using App")
        XCTAssertTrue(answer.waitForExistence(timeout: 20))
        XCTAssertTrue(answerText.contains("Steissin Apteekki"), answerText)

        let nearest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Steissin'")).firstMatch
        let second = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Apteekki CityCenter'")).firstMatch
        XCTAssertEqual(nearest.value as? String, "Expanded")
        XCTAssertEqual(second.value as? String, "Collapsed")
        XCTAssertEqual(largePins, 0, "Only the nearest pin starts out large")
        second.tap()
        XCTAssertEqual(second.value as? String, "Expanded")
        XCTAssertEqual(nearest.value as? String, "Collapsed")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "directions").count, 1)
        // The open pharmacy's pin grows on the map too.
        waitUntil("The open pharmacy's pin is large") { self.largePins == 1 }

        let start = pinSpread
        app.buttons["Zoom out"].tap()
        waitUntil("Zooming out brings the pins together") { self.pinSpread < start * 0.7 }
        app.buttons["Zoom in"].tap()
        waitUntil("Zooming in spreads the pins out") { self.pinSpread > start * 0.8 }
    }

    func testExplainsARefusalAndStillFindsByPlace() {
        app.launch()
        app.buttons["locate"].tap()
        answerPermission("Don’t Allow")
        let notice = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Location access is off'")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 10))

        search("abo")
        app.buttons["Turku"].tap()
        XCTAssertTrue(answer.waitForExistence(timeout: 10))
        XCTAssertEqual(answer.label, "Nearest to the centre of Turku")
        XCTAssertTrue(answerText.hasPrefix("Nearest pharmacy: "), answerText)
        XCTAssertFalse(notice.exists)
    }

    func testSearchKeyPrefersExactTown() {
        app.launch()
        search("Tervo")
        pressSearchKey()
        XCTAssertTrue(answer.waitForExistence(timeout: 10))
        XCTAssertEqual(answer.label, "Nearest to the centre of Tervo")
        XCTAssertEqual(place.value as? String, "Tervo")
    }

    func testSearchKeyPicksTheFirstMatch() {
        app.launch()
        search("kallio")
        pressSearchKey()
        XCTAssertTrue(answer.waitForExistence(timeout: 10))
        XCTAssertEqual(answer.label, "Nearest to the centre of Kallio, Helsinki")
        XCTAssertEqual(place.value as? String, "Kallio, Helsinki")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5), "The keyboard covers the results")
    }

    func testAccessibilityAuditInLightMode() throws { try auditStartAndResults("light", screenChecks) }

    func testAccessibilityAuditInDarkMode() throws {
        XCUIDevice.shared.appearance = .dark
        try auditStartAndResults("dark", screenChecks)
    }

    func testAccessibilityAuditWithTheLargestText() throws {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        try auditStartAndResults("largest text", screenChecks)
    }

    /// These two change the text size themselves, so they run once, from the normal size.
    func testAccessibilityAuditOfTextScaling() throws {
        try auditStartAndResults("scaling", [("text size", .dynamicType), ("clipped text", .textClipped)])
    }

    private typealias Check = (name: String, type: XCUIAccessibilityAuditType)
    private let screenChecks: [Check] = [
        ("contrast", .contrast), ("elements", .elementDetection), ("touch size", .hitRegion),
        ("labels", .sufficientElementDescription), ("traits", .trait),
    ]

    private func auditStartAndResults(_ setting: String, _ checks: [Check]) throws {
        continueAfterFailure = true
        app.launch()
        XCTAssertTrue(place.waitForExistence(timeout: 20))
        // GitHub's simulator has ignored the switch to dark mode, which left the dark audit checking
        // a light screen. So look at the screen, and ask again if need be.
        let isDark = setting == "dark"
        waitUntil("the screen is \(isDark ? "dark" : "light")") {
            if isScreenDark == isDark { return true }
            XCUIDevice.shared.appearance = isDark ? .dark : .light
            return false
        }
        audit("start, \(setting)", checks.filter { $0.type != .elementDetection })
        // Apple draws town names on the map, and this check reports them as missing text.
        let elements = checks.filter { $0.type == .elementDetection }
        if !elements.isEmpty {
            app.launchArguments.append("-without-map")
            app.launch()
            XCTAssertTrue(place.waitForExistence(timeout: 20))
            audit("start without the map, \(setting)", elements)
            app.launchArguments.removeLast()
        }
        // An audit can leave the page scrolled, so the search starts afresh.
        app.launch()
        search("oulu")
        pressSearchKey()
        XCTAssertTrue(answer.waitForExistence(timeout: 10))
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        // The contrast check compares pixels, so it needs the panels and the map to be still.
        Thread.sleep(forTimeInterval: 6)
        audit("results, \(setting)", checks)
    }

    /// Judged by the page colour at the left edge, under the clock.
    private var isScreenDark: Bool {
        guard let image = app.screenshot().image.cgImage,
            let corner = image.cropping(to: CGRect(x: 4, y: image.height / 10, width: 8, height: 8))
        else { return false }
        var grey: UInt8 = 255
        CGContext(
            data: &grey, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        )?.draw(corner, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return grey < 128
    }

    /// Runs one check at a time, because all of them together can run out of time.
    /// Lists every problem at once, instead of stopping at the first.
    private func audit(_ state: String, _ checks: [Check]) {
        let homeBarTop = app.windows.firstMatch.frame.maxY - 34
        for check in checks {
            var problems: [String] = []
            let picture = XCTAttachment(screenshot: app.screenshot())
            picture.name = "\(state), \(check.name)"
            do {
                try app.performAccessibilityAudit(for: check.type) { issue in
                    // Apple draws this link on every map, and its size cannot be changed.
                    if issue.element?.label == "Legal" { return true }
                    // Pixels cannot be compared where text runs off the screen or under the home bar.
                    // The start screen's audit covers the only such text, the data note.
                    if check.type == .contrast, let frame = issue.element?.frame,
                        frame.maxY > homeBarTop || frame.minY < 0 { return true }
                    let element = issue.element.map { "\($0.elementType.rawValue) '\($0.label)' \($0.frame)" }
                    problems.append("\(issue.compactDescription): \(element ?? "no element, \(issue.detailedDescription)")")
                    return true
                }
            } catch {
                problems.append("did not finish: \(error.localizedDescription)")
            }
            if !problems.isEmpty { add(picture) }
            XCTAssertEqual(problems, [], "\(state), \(check.name)")
        }
    }
}
