import Foundation

// MARK: - Guide

/// The guided first match: a real match with stacked decks, played one step at a time.
/// Only the current step's move is accepted, so the script can't be derailed.
nonisolated enum Guide {

    enum Goal: Equatable {
        case play (String, on: String? = nil)
        /// A `nil` target is the enemy hero.
        case attack (String, on: String? = nil)
        case endTurn
    }

    struct Step {
        let text: String
        let goal: Goal
    }

    static let steps: [Step] = [
        // Turn 1
        Step (text: "Cards cost mana, shown in the blue circle. You have 1, enough for the Harpy. Tap her twice to play her.",
              goal: .play ("Harpy")),
        Step (text: "Creatures rest on the turn they arrive, so she can't attack yet. Tap End Turn.",
              goal: .endTurn),
        // Turn 2
        Step (text: "A Cyclops guards the enemy hero. Clear him first: tap Lightning Bolt twice, then tap the Cyclops.",
              goal: .play ("Lightning Bolt", on: "Cyclops")),
        Step (text: "Now the hero is exposed! Tap your Harpy, then tap The Mortal's bar at the top.",
              goal: .attack ("Harpy")),
        Step (text: "You get more mana every turn, so bigger cards come later. Hold any card to read it. Then end your turn.",
              goal: .endTurn),
        // Turn 3
        Step (text: "Perseus doesn't need to rest. He can attack the turn he arrives. Tap him twice.",
              goal: .play ("Perseus")),
        Step (text: "Tap Perseus, then the enemy Harpy. In a fight, both creatures take damage.",
              goal: .attack ("Perseus", on: "Harpy")),
        Step (text: "The way is clear again. Attack The Mortal with your Harpy.",
              goal: .attack ("Harpy")),
        Step (text: "Creatures that survive heal fully when the turn ends. End your turn.",
              goal: .endTurn),
        // Turn 4
        Step (text: "The Minotaur is tough, and he must be attacked first. Tap Curse of Circe twice, then tap him.",
              goal: .play ("Curse of Circe", on: "Minotaur")),
        Step (text: "He's a pig now! Send your Harpy to deal with it.",
              goal: .attack ("Harpy", on: "Pig")),
        Step (text: "Nothing stands in your way. Finish The Mortal with Perseus!",
              goal: .attack ("Perseus")),
    ]

    /// The opening position. The enemy hero has just enough health for the script.
    static func newMatch () -> Match {
        var match = Match (first: .one, decks: (
            stacked (["Harpy", "Lightning Bolt", "Athena", "Curse of Circe", "Medusa", "Perseus", "Zeus", "Apollo"]),
            stacked (["Cyclops", "Harpy", "Minotaur", "Hades", "Ares", "Hydra", "Poseidon", "Necromancy"])))
        match.two.health = 5
        return match
    }

    private static func stacked (_ top: [String]) -> [Card] {
        let deck = Card.newDeck ()
        return top.compactMap { name in deck.first { $0.name == name } } + deck.filter { !top.contains ($0.name) }
    }

    /// The scripted opponent plays one creature a turn.
    static func opponentAction (in match: Match) -> GameAction {
        let me = match [match.active], plan = ["Cyclops", "Harpy", "Minotaur"]
        guard plan.indices.contains (me.turnsTaken - 1),
              let card = me.hand.first (where: { $0.name == plan [me.turnsTaken - 1] }) else { return .endTurn }
        return .play (cardID: card.id)
    }
}
