import StoreKitTest
import XCTest

/// Taps through the real app.
final class OLYMPUSUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp () {
        continueAfterFailure = false
        app = XCUIApplication ()
    }

    /// Starts with a set amount of XP that isn't saved, so every run is the same.
    private func launch (xp: Int = 0, demo: String? = nil, boost: Bool = false, labours: Int = 0, ranked: Int = 0) {
        app.launchArguments = ["-testXP", "\(xp)", "-testRanked", "\(ranked)", "-testLabours", "\(labours)", "-testBoost", boost ? "YES" : "NO", "-hasSeenGuide", xp > 0 ? "YES" : "NO"] + (demo.map { ["-demo", $0] } ?? [])
        app.launch ()
        if demo == nil { XCTAssertTrue (app.buttons ["Play"].waitForExistence (timeout: 15)) }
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

        guide ("Perseus doesn't"); sleep (1); shot ("guide perseus"); play ("Perseus")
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
        launch (xp: 1500)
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

    func testCollection () {
        launch (xp: 1500)
        app.buttons ["Cards & Decks"].tap ()
        XCTAssertTrue (item ("Zeus. ").exists); shot ("cards 1")
        for i in 2...4 { app.swipeUp (velocity: .fast); app.swipeUp (velocity: .fast); sleep (1); shot ("cards \(i)") }
        let geryon = app.descendants (matching: .any).matching (NSPredicate (format: "label BEGINSWITH 'Geryon. '")).firstMatch
        for _ in 0..<12 where !(geryon.exists && geryon.isHittable) { app.swipeUp () }
        geryon.tap (); sleep (1); shot ("card detail")
    }

    func testDecks () {
        launch (xp: 1500)
        app.buttons ["Cards & Decks"].tap ()
        app.buttons ["Decks"].tap ()
        app.buttons ["New Deck"].tap ()
        XCTAssertTrue (app.staticTexts ["Ready to play"].waitForExistence (timeout: 5)); shot ("deck 1")
        item ("Harpy. ").tap ()
        XCTAssertTrue (app.staticTexts ["Add 1 more."].waitForExistence (timeout: 5)); shot ("deck 2")
        app.buttons ["More"].tap (); app.buttons ["Take Out All Cards"].tap ()
        XCTAssertTrue (app.staticTexts ["Add 28 more."].waitForExistence (timeout: 5))
        item ("Centaur. ").tap ()
        app.buttons ["Auto-fill"].tap ()
        XCTAssertTrue (app.staticTexts ["Ready to play"].waitForExistence (timeout: 5)); shot ("deck 3")
        app.navigationBars.buttons.firstMatch.tap ()
        item ("Deck 1").tap (); sleep (1); shot ("deck 4")
        XCTAssertTrue (app.staticTexts ["In use"].exists)
        app.buttons ["Edit Deck 1"].tap (); app.buttons ["More"].tap (); app.buttons ["Delete Deck"].tap (); app.buttons ["Delete"].tap ()
        XCTAssertTrue (app.buttons ["New Deck"].waitForExistence (timeout: 5))
        XCTAssertFalse (app.buttons ["Edit Deck 1"].exists); shot ("deck 5")
    }

    func testLevels () {
        launch (xp: 9400)
        shot ("level menu")
        item ("Level 40, Titan").tap ()
        XCTAssertTrue (app.buttons ["Use a booster"].waitForExistence (timeout: 5)); shot ("level 1")
        app.buttons ["Use a booster"].tap ()
        XCTAssertTrue (item ("Double XP for your next 5 wins").exists)
        item ("Laurel, Tap to use").tap ()
        item ("Summit, Tap to use").tap (); app.swipeUp (velocity: .slow); sleep (1); shot ("level 2")
        item ("Heroic Gold, Tap to use").tap (); sleep (1); shot ("level 3")
        XCTAssertTrue (item ("Heroic Gold, In use").exists)
        app.swipeUp (); sleep (1); shot ("level 4")
        app.navigationBars.buttons.firstMatch.tap ()
        app.buttons ["Play"].tap (); item ("Mortal").tap ()
        XCTAssertTrue (app.buttons ["Quit match"].waitForExistence (timeout: 8)); sleep (3); shot ("looks in a match")
    }

    /// Wins posed matches, to see what levelling up looks like.
    func testRewards () {
        for (xp, name) in [(515, "two levels"), (390, "title"), (1050, "look"), (650, "no level")] {
            launch (xp: xp, demo: "win", boost: xp == 515)
            item ("Zeus, attack").tap (); item ("The God. Health").tap ()
            XCTAssertTrue (app.staticTexts ["VICTORY"].waitForExistence (timeout: 10)); sleep (1); shot ("reward \(name)")
            XCTAssertTrue (app.staticTexts [xp == 515 ? "+180 XP  (doubled)" : "+90 XP"].exists)
        }
    }

    func testLabours () {
        launch (xp: 1500)
        shot ("labour menu")
        app.buttons ["The Twelve Labours"].tap ()
        item ("Labour 1, The Nemean Lion").tap ()
        XCTAssertTrue (app.buttons ["Fight"].waitForExistence (timeout: 5)); sleep (1); shot ("labour 1")
        app.buttons ["Fight"].tap ()
        XCTAssertTrue (item ("Nemean Lion, attack 4").exists); sleep (3); shot ("labour 2")
        app.buttons ["End Turn"].tap (); sleep (6)
        app.buttons ["Quit match"].tap (); app.buttons ["Quit"].tap ()
        XCTAssertTrue (item ("Labour 1, The Nemean Lion").exists); sleep (1); shot ("labour 3")

        launch (xp: 1500, labours: 10)
        app.buttons ["The Twelve Labours"].tap (); sleep (1); shot ("labour 4")
        item ("Labour 11, The Golden Apples").tap (); app.buttons ["Fight"].tap (); sleep (4); shot ("labour 5")
        item ("YOUR TURN").tap (); sleep (1); shot ("labour 6")
    }

    func testLabourWin () {
        launch (xp: 400, demo: "labour", labours: 3)
        item ("Zeus, attack").tap (); item ("Wild Boar. Health").tap ()
        XCTAssertTrue (app.staticTexts ["VICTORY"].waitForExistence (timeout: 10)); sleep (1); shot ("labour won 1")
        XCTAssertTrue (app.staticTexts ["+200 XP"].exists)
        XCTAssertTrue (item ("Erymanthian Boar. ").exists)
        app.buttons ["Play Again"].tap ()
        XCTAssertTrue (item ("Wild Boar. Health 25").exists)
    }

    func testGlory () {
        launch (xp: 1500, labours: 6, ranked: 13)
        app.buttons ["Glory"].tap ()
        XCTAssertTrue (item ("Gold League, 300 points").exists); sleep (1); shot ("glory 1")
        app.swipeUp (); sleep (1); shot ("glory 2")
        app.navigationBars.buttons.firstMatch.tap ()
        XCTAssertFalse (app.buttons ["Shop"].exists, "no shop without the App Store")
    }

    func testShop () throws {
        // The iOS 26.3 simulator ignores the test store and asks the real App Store instead.
        guard #available (iOS 27.0, *) else { throw XCTSkip ("the test store needs iOS 27") }
        let file = URL (fileURLWithPath: #filePath).deletingLastPathComponent ().deletingLastPathComponent ().appendingPathComponent ("OLYMPUS.storekit")
        // The test store can only serve an app that is already installed.
        launch (xp: 1500)
        let session = try SKTestSession (contentsOf: file)
        session.resetToDefaultState ()
        session.clearTransactions ()
        session.disableDialogs = true
        defer { session.clearTransactions () }

        launch (xp: 1500)
        XCTAssertTrue (app.buttons ["Shop"].waitForExistence (timeout: 50)); shot ("shop menu")
        app.buttons ["Shop"].tap ()
        XCTAssertTrue (app.buttons ["Buy 3 Boosters for $0.99"].waitForExistence (timeout: 10)); sleep (1); shot ("shop 1")
        app.swipeUp (); sleep (1); shot ("shop 2")
        app.swipeDown ()
        app.buttons ["Buy 3 Boosters for $0.99"].tap (); sleep (3)
        app.buttons ["Buy Underworld Looks for $1.99"].tap ()
        XCTAssertTrue (app.buttons ["Buy Underworld Looks for $1.99"].waitForNonExistence (timeout: 10))
        XCTAssertFalse (app.buttons ["Buy Patron of Olympus for $7.99"].exists, "never sells the same thing twice")
        app.buttons ["Buy Blessing of Athena for $4.99"].tap ()
        XCTAssertTrue (app.buttons ["Buy 3 Boosters for $0.99"].waitForNonExistence (timeout: 10)); shot ("shop 3")
        app.navigationBars.buttons.firstMatch.tap ()
        item ("Level 12").tap ()
        XCTAssertTrue (app.staticTexts ["Boosters: 5"].waitForExistence (timeout: 5)); shot ("shop 4")
        app.swipeUp (velocity: .slow); sleep (1); shot ("shop 5")
    }
}
