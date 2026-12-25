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
        app.buttons["Done"].tap()
        // By now the pretend server has news. See tools/pretend.py.
        for i in 0 ..< 14 { shot("live-\(String(format: "%02d", i))"); wait(2.2) }
        XCTAssertEqual(app.state, .runningForeground)
    }

    func test2Widgets() {
        XCUIApplication().launch() // so that iOS knows about its widgets
        wait(2)
        XCUIDevice.shared.press(.home)
        wait(1.5)
        shot("home-before")
        guard add(page: 1) else { note("tree", home.debugDescription); shot("stuck"); return }
        wait(6)
        look(1)
        // The rest through the menu of the widget itself.
        for (size, name) in [(2, "Large widget"), (3, "Extra Large Portrait widget")] {
            home.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.17)).press(forDuration: 1.4)
            wait(1)
            guard tap(name, exact: true, timeout: 5) else { note("tree-\(size)", home.debugDescription); shot("stuck-\(size)"); XCUIDevice.shared.press(.home); wait(1); continue }
            wait(9)
            look(size)
        }
    }

    /// Two pictures. On a simulated Home Screen no widget moves, not even a plain timer. In the gallery they do.
    private func look(_ size: Int) {
        _ = home.buttons["Next test"].firstMatch.waitForExistence(timeout: 40)
        for i in 0 ..< 9 {
            shot("trial-\(size)-\(i)")
            home.coordinate(withNormalizedOffset: CGVector(dx: size == 0 ? 0.24 : 0.5, dy: 0.17)).tap(); wait(4)
        }
    }

    /// Drops the hook and pulls it up until someone bites, then looks into the album.
    private func fish(_ size: Int) {
        let water = home.coordinate(withNormalizedOffset: CGVector(dx: size == 0 ? 0.24 : 0.5, dy: 0.17))
        let tank = home.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Fish tank: '")).firstMatch
        var story = ""
        // Until the widget is drawn, a tap would open the app.
        _ = tank.waitForExistence(timeout: 40)
        for i in 0 ..< 12 {
            water.tap(); wait(1.8)
            if i == 0 { shot("fishing-\(size)-hook") }
            story += "\(i) hook: \(tank.exists ? tank.label : "?")\n"
            wait(Double(i % 4))
            water.tap(); wait(1.8)
            let line = tank.exists ? tank.label : "?"
            story += "\(i) up: \(line)\n"
            if i == 0 { shot("fishing-\(size)-first") }
            if line.contains("to go") || line.contains("whale") { shot("fishing-\(size)-caught"); break }
        }
        wait(11); shot("fishing-\(size)-calm")
        story += "calm: \(tank.exists ? tank.label : "?")\n"
        if tap("Show the album", exact: true, timeout: 4) {
            wait(2); shot("fishing-\(size)-album")
            water.tap(); wait(2); shot("fishing-\(size)-closed")
        } else {
            story += "no album button\n"
        }
        note("story-\(size)", story)
        XCTAssertNotEqual(home.state, .notRunning)
    }

    /// Long press, Edit, Add Widget, search, swipe to the size, Add Widget, Done.
    private func add(page: Int) -> Bool {
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).press(forDuration: 2.2)
        wait(1)
        // A long press on an icon or a widget opens its menu first.
        let edit = home.buttons.matching(NSPredicate(format: "label == %@", "Edit Home Screen")).firstMatch
        if edit.exists { edit.tap(); wait(1.2) }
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
        // In the gallery the fish swim, so this shows whether Clock and iOS agree on where they are.
        var times = ""
        for i in 0 ..< 3 {
            let before = Date().timeIntervalSince1970
            shot("swim-\(i)")
            times += "\(i) \(before) \(Date().timeIntervalSince1970)\n"
            wait(4)
        }
        note("times", times)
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
