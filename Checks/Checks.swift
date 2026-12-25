import XCTest

/// Opens the app, puts the widgets on a real (simulated) Home Screen, and takes pictures of everything.
/// The pictures are looked at by hand: do they look right, and did the fish move between two of them?
final class Checks: XCTestCase {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() { continueAfterFailure = true }

    private func shot(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name; picture.lifetime = .keepAlways
        add(picture)
    }

    private func note(_ name: String, _ text: String) {
        let file = XCTAttachment(string: text)
        file.name = name; file.lifetime = .keepAlways
        add(file)
    }

    private func wait(_ seconds: Double) { Thread.sleep(forTimeInterval: seconds) }

    func test1App() {
        let app = XCUIApplication()
        app.launchArguments = ["-lights", "day"]
        app.launch()
        wait(3)
        shot("app-1"); wait(1); shot("app-2")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3)).tap()
        wait(0.7); shot("app-food-1"); wait(1.2); shot("app-food-2")
        app.buttons["light"].tap(); wait(0.6); shot("app-dusk")
        app.buttons["light"].tap(); wait(0.6); shot("app-night")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.93)).tap(); wait(0.4); shot("app-crab")
        app.buttons["list"].tap(); wait(1.2); shot("app-list")
        XCTAssertEqual(app.state, .runningForeground)
    }

    func test2Widgets() {
        XCUIApplication().launch() // so that iOS knows about its widgets
        wait(2)
        XCUIDevice.shared.press(.home)
        wait(1.5)
        shot("home-before")
        // From the biggest to the smallest, each its own turn through the gallery.
        #if NO_TALL
        let sizes = [2, 1, 0]
        #else
        let sizes = [3, 2, 1, 0]
        #endif
        for size in sizes {
            guard add(page: size) else { note("tree-\(size)", home.debugDescription); shot("stuck-\(size)"); XCUIDevice.shared.press(.home); wait(1); continue }
            wait(3)
            for i in 0 ..< 5 { shot("widget-\(size)-\(i)"); wait(0.5) }
        }
    }

    /// Long press, Edit, Add Widget, search, swipe to the size, Add Widget, Done.
    private func add(page: Int) -> Bool {
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).press(forDuration: 2.2)
        wait(1)
        shot("step-edit-\(page)")
        guard tap("Edit", exact: true) else { return false }
        wait(0.8)
        guard tap("Add Widget") else { return false }
        wait(2)
        shot("step-gallery-\(page)")
        let search = home.searchFields.firstMatch
        guard search.waitForExistence(timeout: 8) else { return false }
        search.tap(); wait(0.8); search.typeText("Nyx"); wait(1.5)
        shot("step-search-\(page)")
        guard tap("Nyx Tank") else { return false }
        wait(2)
        for _ in 0 ..< page { home.swipeLeft(); wait(0.8) }
        shot("step-size-\(page)")
        guard tap("Add Widget") else { return false }
        wait(1.5)
        if !tap("Done", exact: true, timeout: 3) { XCUIDevice.shared.press(.home) }
        return true
    }

    @discardableResult
    private func tap(_ label: String, exact: Bool = false, timeout: Double = 8) -> Bool {
        let match = NSPredicate(format: exact ? "label == %@" : "label CONTAINS %@", label), end = Date().addingTimeInterval(timeout)
        while Date() < end {
            for kind in [home.buttons, home.menuItems, home.cells, home.staticTexts, home.otherElements] {
                let found = kind.matching(match).allElementsBoundByIndex.last(where: \.isHittable)
                if let found { found.tap(); return true }
            }
            wait(0.4)
        }
        return false
    }
}
