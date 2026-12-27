#if DEBUG
import SwiftUI

/// Posed matches for the App Store screenshots: launch with `-demo battle` and so on.
/// Not part of the released app.
struct Demo: View {
    let name: String

    static var current: Demo? { UserDefaults.standard.string (forKey: "demo").map (Demo.init) }

    var body: some View {
        switch name {
        case "battle":
            GameBoardView (mode: .ai (.god), position: match (
                mine: ["Heracles", "Zeus", "Athena"], theirs: ["Medusa", "Cyclops", "Hydra"],
                hand: ["Lightning Bolt", "Perseus", "Poseidon", "Medea"], mana: 7, health: (22, 17)))
        case "spell":
            GameBoardView (mode: .ai (.hero), position: match (
                mine: ["Leonidas", "Achilles"], theirs: ["Hades", "Minotaur", "Harpy", "Cerberus"],
                hand: ["Olympian Blessing", "Curse of Circe", "Apollo", "Trojan Horse"], mana: 5, health: (19, 24)))
        case "win":
            GameBoardView (mode: .ai (.god), position: match (
                mine: ["Zeus", "Ares", "Achilles"], theirs: [], hand: ["Lightning Bolt", "Athena", "Hydra"], mana: 8, health: (12, 3)))
        case "labour":
            // One hit from winning the fourth Labour.
            GameBoardView (mode: .labour (Labour.all [3]), position: {
                var position = match (mine: ["Zeus", "Ares"], theirs: [], hand: ["Athena"], mana: 5, health: (22, 3))
                position.labour = 4
                return position
            }())
        default:
            EmptyView ()
        }
    }

    private func match (mine: [String], theirs: [String], hand: [String], mana: Int, health: (Int, Int)) -> Match {
        func cards (_ names: [String]) -> [Card] { names.compactMap { name in Card.newDeck ().first { $0.name == name } } }
        var match = Match ()
        match.one.board = cards (mine).map { var card = $0; card.canAttack = true; return card }
        match.two.board = cards (theirs)
        match.one.hand = cards (hand)
        match.one.mana = mana; match.one.maxMana = mana; match.one.turnsTaken = mana
        match.two.maxMana = mana; match.two.turnsTaken = mana - 1
        match.one.health = health.0; match.two.health = health.1
        match.events = [GameEvent (kind: .turnStarted, side: .one, amount: mana)]
        return match
    }
}
#endif
