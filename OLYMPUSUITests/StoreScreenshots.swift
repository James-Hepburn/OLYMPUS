import XCTest

/// Takes the raw App Store pictures. Skipped in normal test runs. See Tools/make_screenshots.sh.
final class StoreScreenshots: XCTestCase {
    private let app = XCUIApplication ()

    override func setUpWithError () throws {
        try XCTSkipUnless (ProcessInfo.processInfo.environment ["STORE_SCREENSHOTS"] == "1", "only for making store pictures")
        continueAfterFailure = false
    }

    private func launch (_ arguments: String...) {
        app.launchArguments = arguments + ["-stats.wins", "14", "-stats.losses", "5", "-stats.streak", "4", "-stats.bestStreak", "6", "-hasSeenGuide", "YES"]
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
        tap ("Zeus, attack"); tap ("The God. Health"); sleep (2); shot ("6 win")
    }

    func testMenus () {
        launch ()
        tap ("Card Collection"); shot ("3 cards")
        launch ()
        tap ("Play"); shot ("4 opponents")
        launch ()
        tap ("How to Play"); tap ("Play the Guided Match"); shot ("5 guide")
    }
}
