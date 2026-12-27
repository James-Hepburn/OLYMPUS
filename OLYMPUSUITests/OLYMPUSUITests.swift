import XCTest

/// Taps through the real app.
final class OLYMPUSUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp () {
        continueAfterFailure = false
        app = XCUIApplication ()
    }

    private func launch (played: Int = 0) {
        // Launch arguments override saved settings, so every run starts the same way.
        app.launchArguments = ["-stats.wins", "\(played)", "-stats.losses", "0", "-stats.streak", "0", "-stats.bestStreak", "0",
                               "-hasSeenGuide", played > 0 ? "YES" : "NO"]
        app.launch ()
        XCTAssertTrue (app.buttons ["Play"].waitForExistence (timeout: 15))
    }

    private func shot (_ name: String) {
        let picture = XCTAttachment (screenshot: XCUIScreen.main.screenshot ())
        picture.name = name
        picture.lifetime = .keepAlways
        add (picture)
    }

    /// The card or creature whose label starts with `text`.
    private func item (_ text: String) -> XCUIElement {
        let found = app.descendants (matching: .any).matching (NSPredicate (format: "label BEGINSWITH %@", text)).firstMatch
        XCTAssertTrue (found.waitForExistence (timeout: 8), "\(text) is on screen")
        return found
    }

    /// Waits until the guide says something containing `text`.
    private func guide (_ text: String) {
        let step = app.descendants (matching: .any).matching (NSPredicate (format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue (step.waitForExistence (timeout: 12), "guide says: \(text)")
    }

    private func play (_ card: String) { item ("\(card). ").tap (); item ("\(card). ").tap () }

    func testGuidedMatch () {
        launch ()
        app.buttons ["Play"].tap ()

        guide ("enough for the Harpy"); shot ("guide 1")
        // Wrong moves do nothing.
        app.buttons ["End Turn"].tap ()
        item ("Lightning Bolt. ").tap ()
        guide ("enough for the Harpy")
        play ("Harpy")
        guide ("Creatures rest"); shot ("guide 2")
        app.buttons ["End Turn"].tap ()

        guide ("A Cyclops guards"); shot ("guide 3")
        play ("Lightning Bolt"); item ("Cyclops, attack").tap ()
        guide ("exposed"); item ("Harpy, attack").tap (); shot ("guide 4")
        item ("The Mortal. Health 5").tap ()
        guide ("more mana every turn"); app.buttons ["End Turn"].tap ()

        guide ("Perseus doesn't"); play ("Perseus")
        guide ("Tap Perseus, then"); shot ("guide 5")
        item ("Perseus, attack").tap ()
        // The enemy's Harpy is higher up the screen than ours.
        let harpies = app.descendants (matching: .any).matching (NSPredicate (format: "label BEGINSWITH 'Harpy, attack'")).allElementsBoundByIndex
        harpies.min { $0.frame.minY < $1.frame.minY }?.tap ()
        guide ("clear again"); item ("Harpy, attack").tap (); item ("The Mortal. Health 4").tap ()
        guide ("heal fully"); app.buttons ["End Turn"].tap ()

        guide ("The Minotaur is tough"); play ("Curse of Circe"); shot ("guide 6"); item ("Minotaur, attack").tap ()
        guide ("a pig now"); shot ("guide 7"); item ("Harpy, attack").tap (); item ("Pig, attack").tap ()
        guide ("Finish"); item ("Perseus, attack").tap (); item ("The Mortal. Health 3").tap ()

        XCTAssertTrue (app.staticTexts ["VICTORY"].waitForExistence (timeout: 10)); shot ("guide 8")
        app.buttons ["Fight for Real"].tap ()
        XCTAssertTrue (item ("The Mortal. Health 30").exists)
        XCTAssertFalse (app.descendants (matching: .any) ["guide"].exists)
        shot ("real match")
    }

    func testMenus () {
        launch (played: 3)
        shot ("menu")
        app.buttons ["Play"].tap ()
        XCTAssertTrue (app.staticTexts ["Choose your opponent"].waitForExistence (timeout: 5)); shot ("difficulty")
        app.swipeDown (velocity: .fast)
        app.buttons ["How to Play"].tap ()
        XCTAssertTrue (app.buttons ["Play the Guided Match"].waitForExistence (timeout: 5)); shot ("how to play")
        app.navigationBars.buttons.firstMatch.tap ()
        app.buttons ["Play Online"].tap ()
        XCTAssertTrue (app.buttons ["Back"].waitForExistence (timeout: 5))
        sleep (6); shot ("online")
    }
}
