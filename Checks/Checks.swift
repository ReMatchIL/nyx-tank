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

    func test2Widgets() {
        XCUIApplication().launch()
        wait(2)
        XCUIDevice.shared.press(.home)
        wait(1.5)
        _ = add(page: 1)
    }

    /// Two pictures. On a simulated Home Screen no widget moves, not even a plain timer. In the gallery they do.
    private func look(_ size: Int) {
        for i in 0 ..< 2 { shot("widget-\(size)-\(i)"); wait(1) }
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
        wait(40)
        var times = ""
        for i in 0 ..< 12 {
            let a = Date().timeIntervalSince1970
            shot("dial-\(i)")
            times += "\(i) \(a) \(Date().timeIntervalSince1970)\n"
            wait(i == 5 ? 30 : 2.3)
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
