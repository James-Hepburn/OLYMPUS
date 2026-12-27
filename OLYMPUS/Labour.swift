import Foundation

// MARK: - Labour

/// One of the Twelve Labours: a fight with its own twist and three stars to earn.
/// The twists themselves are rules, so they live in `Match`.
nonisolated struct Labour: Identifiable, Equatable {
    let id: Int
    let name: String
    /// The enemy's name during the match.
    let foe: String
    let twist: String
    /// What the third star asks for.
    let goal: String
    let health: Int
    /// How many cards the enemy starts with. Fewer makes up for a strong twist.
    let hand: Int
    let difficulty: Difficulty
    /// Cards always in the enemy's deck. The rest is random.
    let cards: [String]

    static let healthGoal = 15
    static let maxStars = 36

    /// The card for winning it the first time.
    var card: Card { Card.labourCards [id - 1] }
    /// XP for winning it the first time.
    var xp: Int { 100 + 25 * id }

    static let all: [Labour] = [
        Labour (id: 1, name: "The Nemean Lion", foe: "Nemean Lion",
                twist: "A lion guards your enemy and never leaves his side. Spells can't touch him, and you must attack him first.",
                goal: "Win without casting a spell", health: 20, hand: 4, difficulty: .mortal, cards: ["Griffin", "Centaur", "Harpy"]),
        Labour (id: 2, name: "The Lernaean Hydra", foe: "Hydra",
                twist: "The enemy grows a new Hydra Head every turn.",
                goal: "Destroy 8 Hydra Heads", health: 20, hand: 2, difficulty: .mortal, cards: ["Hydra", "Medusa", "Cetus"]),
        Labour (id: 3, name: "The Ceryneian Hind", foe: "The Hind",
                twist: "Win within 10 turns, or the hind escapes.",
                goal: "Win within 7 turns", health: 20, hand: 4, difficulty: .mortal, cards: ["Artemis", "Centaur", "Atalanta"]),
        Labour (id: 4, name: "The Erymanthian Boar", foe: "Wild Boar",
                twist: "Deep snow. Every creature rests one extra turn before it can attack.",
                goal: "Lose 4 creatures or fewer", health: 25, hand: 4, difficulty: .hero, cards: ["Centaur", "Chimera", "Ajax"]),
        Labour (id: 5, name: "The Augean Stables", foe: "King Augeas",
                twist: "Three Filth cards clog your hand. Pay 1 mana to clear each one.",
                goal: "Clear all the Filth by turn 5", health: 30, hand: 4, difficulty: .hero, cards: ["Minotaur", "Pegasus", "Cyclops"]),
        Labour (id: 6, name: "The Stymphalian Birds", foe: "The Flock",
                twist: "The enemy starts with three birds in play.",
                goal: "Destroy all three birds by turn 4", health: 25, hand: 2, difficulty: .hero, cards: ["Harpy", "Griffin", "Pegasus", "Siren"]),
        Labour (id: 7, name: "The Cretan Bull", foe: "Cretan Bull",
                twist: "A bull starts in play and gains 1 attack every turn.",
                goal: "Win within 12 turns", health: 15, hand: 1, difficulty: .hero, cards: ["Minotaur", "Charybdis"]),
        Labour (id: 8, name: "The Mares of Diomedes", foe: "Diomedes",
                twist: "Each creature you lose heals the enemy for 2.",
                goal: "Lose 4 creatures or fewer", health: 25, hand: 4, difficulty: .hero, cards: ["Ares", "Fury", "Hector"]),
        Labour (id: 9, name: "The Belt of Hippolyta", foe: "Hippolyta",
                twist: "Enemy creatures can attack the turn they arrive.",
                goal: "Play 4 heroes", health: 25, hand: 1, difficulty: .hero, cards: ["Atalanta", "Theseus", "Ares", "Achilles"]),
        Labour (id: 10, name: "The Cattle of Geryon", foe: "Geryon",
                twist: "Geryon has three bodies. Beat him three times, at 12 health each.",
                goal: "Win within 16 turns", health: 12, hand: 4, difficulty: .god, cards: ["Minotaur", "Chimera", "Cerberus"]),
        Labour (id: 11, name: "The Golden Apples", foe: "Atlas",
                twist: "You hold up the sky. Survive 8 turns with 1 less mana each turn.",
                goal: "Destroy 4 creatures", health: 30, hand: 6, difficulty: .god, cards: ["Hera", "Hector", "Ajax"]),
        Labour (id: 12, name: "Cerberus", foe: "Cerberus",
                twist: "The first three creatures the enemy loses come back.",
                goal: "Win without playing a god", health: 30, hand: 2, difficulty: .god, cards: ["Cerberus", "Hades", "Charon", "Shade", "Thanatos"]),
    ]

    /// The enemy's deck: its own cards, then random ones that get rarer as the Labours go on.
    func deck () -> [Card] {
        var deck = Deck (id: 0, name: "", cards: cards)
        deck.fill (from: Set (Deck.starter.cards + (2...(3 * id + 1)).compactMap { if case .card (let name)? = Reward.at ($0) { return name }; return nil }))
        return Deck.deal (deck.cards)
    }

    // MARK: Stars

    /// The stars a finished match earned: 1 for winning, 2 for health, 4 for the goal.
    func stars (in match: Match) -> Int {
        guard match.winner == .one else { return 0 }
        return 1 + (match.one.health >= Labour.healthGoal ? 2 : 0) + (meetsGoal (match) ? 4 : 0)
    }

    private func meetsGoal (_ match: Match) -> Bool {
        let turns = match.one.turnsTaken
        func count (_ key: String) -> Int { match.tally [key] ?? 0 }
        switch id {
        case 1:     return count ("spell") == 0
        case 2:     return count ("killed Hydra Head") >= 8
        case 3:     return turns <= 7
        case 4, 8:  return count ("lost") <= 4
        case 5:     return count ("filth 5") >= 3
        case 6:     return count ("birds 4") >= 3
        case 7:     return turns <= 12
        case 9:     return count ("hero") >= 4
        case 10:    return turns <= 16
        case 11:    return count ("killed") >= 4
        default:    return count ("god") == 0
        }
    }
}

// MARK: - Starting a Labour

nonisolated extension Match {
    /// Sets up a Labour. The player is always `.one` and goes first.
    init (labour: Labour, deck: [Card]) {
        self.init (first: .one, decks: (deck, labour.deck ()))
        self.labour = labour.id
        two.health = labour.health
        let cards = two.hand + two.deck
        two.hand = Array (cards.prefix (labour.hand))
        two.deck = Array (cards.dropFirst (labour.hand))
        /// Puts a beast in play. It can first attack on the enemy's second turn.
        func beast (_ name: String) -> Card {
            var card = Card.named (name)!
            card.id = UUID ().uuidString
            card.isToken = true
            card.isBurdened = true
            return card
        }
        switch labour.id {
        case 1:  two.board = [beast ("Nemean Lion")]
        case 5:  one.hand += (0..<3).map { _ in Card.filth () }
        case 6:  two.board = (0..<3).map { _ in beast ("Stymphalian Birds") }
        case 7:  two.board = [beast ("Cretan Bull")]
        case 11: one.maxMana -= 1; one.mana = one.maxMana
        default: break
        }
        events = [GameEvent (kind: .turnStarted, side: .one, amount: one.mana)]
    }

    /// Where the twist stands, in a few words.
    var labourStatus: String? {
        switch labour {
        case 3:  return "Turn \(one.turnsTaken) of \(Match.hindTurns)"
        case 10: return "Body \(labourCount + 1) of 3"
        case 11: return "Turn \(min (one.turnsTaken, Match.skyTurns)) of \(Match.skyTurns)"
        case 12: return labourCount < 3 ? "\(3 - labourCount) return\(labourCount == 2 ? "s" : "") left" : nil
        default: return nil
        }
    }
}
