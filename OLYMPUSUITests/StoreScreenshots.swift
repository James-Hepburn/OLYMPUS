import XCTest

/// Takes the raw App Store pictures. Skipped in normal test runs. See Tools/make_screenshots.sh.
final class StoreScreenshots: XCTestCase {
    private let app = XCUIApplication ()

    override func setUpWithError () throws {
        try XCTSkipUnless (ProcessInfo.processInfo.environment ["STORE_SCREENSHOTS"] == "1", "only for making store pictures")
        continueAfterFailure = false
    }

    private func launch (_ arguments: String...) {
        app.launchArguments = (arguments.contains ("-testXP") ? [] : ["-testXP", "1500"]) + arguments + ["-hasSeenGuide", "YES"]
        app.launch ()
    }

    private func tap (_ text: String) {
        let item = app.descendants (matching: .any).matching (NSPredicate (format: "label BEGINSWITH %@", text)).firstMatch
        XCTAssertTrue (item.waitForExistence (timeout: 15), text)
        item.tap ()
    }

    private func shot (_ name: String) {
        sleep (2)
        let picture = XCTAttachment (screenshot: XCUIScreen.main.screenshot ())
        picture.name = name
        picture.lifetime = .keepAlways
        add (picture)
    }

    func testMatches () {
        launch ("-demo", "battle")
        tap ("Zeus, attack"); shot ("1 battle")
        launch ("-demo", "spell")
        tap ("Curse of Circe. "); tap ("Curse of Circe. "); shot ("2 spell")
        launch ("-demo", "win")
        tap ("Zeus, attack"); tap ("The God. Health"); sleep (2); shot ("8 win")
    }

    func testMenus () {
        launch ("-testLabours", "8")
        tap ("The Twelve Labours"); shot ("3 labours")
        launch ("-testXP", "5200", "-testLabours", "8")
        tap ("Cards & Decks"); shot ("4 cards")
        tap ("Decks"); tap ("New Deck"); shot ("5 deck")
        launch ("-testLabours", "8", "-testRanked", "24")
        tap ("Glory"); shot ("6 leagues")
        launch ()
        tap ("How to Play"); tap ("Play the Guided Match"); shot ("7 guide")
    }
}
