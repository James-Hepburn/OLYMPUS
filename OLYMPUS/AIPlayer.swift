import Foundation

// MARK: - Difficulty

nonisolated enum Difficulty: String, CaseIterable, Identifiable {
    case mortal, hero, god
    var id: String { rawValue }

    var title: String {
        switch self {
        case .mortal: return "Mortal"
        case .hero:   return "Hero"
        case .god:    return "God"
        }
    }
    var subtitle: String {
        switch self {
        case .mortal: return "Learning the ropes. Makes mistakes."
        case .hero:   return "Plays its cards sensibly."
        case .god:    return "Plans its whole turn. Shows no mercy."
        }
    }

    /// How many alternative lines the AI keeps in mind while planning.
    fileprivate var beamWidth: Int { self == .god ? 10 : (self == .hero ? 2 : 1) }
    /// Random error added to every judgement.
    fileprivate var noise: Double { self == .god ? 0 : (self == .hero ? 1.5 : 7) }
}

// MARK: - AIPlayer

/// Chooses the AI's next action by trying out its options on a copy of the match.
///
/// It uses the real rules engine for every simulated move, so card interactions
/// (Medusa, Divine Shield, Ares, Leonidas...) are understood without special cases.
/// It never looks at the human's hand or at the order of either deck.
nonisolated enum AIPlayer {

    static func nextAction (in match: Match, difficulty: Difficulty) -> GameAction {
        let side = match.active

        // Shuffle the simulated deck so planned draws aren't based on hidden knowledge.
        var start = match
        start [side].deck.shuffle ()

        struct Line { var match: Match; var first: GameAction?; var score: Double }

        func judge (_ m: Match) -> Double {
            evaluate (m, for: side) + (difficulty.noise > 0 ? Double.random (in: -difficulty.noise...difficulty.noise) : 0)
        }

        let stop = Line (match: start, first: nil, score: judge (start))
        var best = stop
        var beam = [stop]

        for _ in 0..<12 {
            var next: [Line] = []
            for line in beam {
                for action in line.match.legalActions () where action != .endTurn {
                    var m = line.match
                    guard m.apply (action) else { continue }
                    next.append (Line (match: m, first: line.first ?? action, score: judge (m)))
                }
            }
            guard !next.isEmpty else { break }
            next.sort { $0.score > $1.score }
            beam = Array (next.prefix (difficulty.beamWidth))
            if beam [0].score > best.score { best = beam [0] }
            if best.match.winner == side { break }
        }

        guard let action = best.first else { return .endTurn }
        return withRealChoice (action, in: match)
    }

    /// Odysseus was planned against a shuffled deck. Once he is actually played, pick
    /// the better of the two cards really on top, as a human would.
    private static func withRealChoice (_ action: GameAction, in match: Match) -> GameAction {
        guard case .play (let id, _, _) = action,
              let card = match [match.active].hand.first (where: { $0.id == id }), card.name == "Odysseus",
              case .pick (let options) = match.requirement (for: card, side: match.active) else { return action }
        let budget = match [match.active].maxMana + 1
        let choice = options.max { value (ofOffered: $0, budget: budget) < value (ofOffered: $1, budget: budget) }
        return .play (cardID: id, choice: choice?.id)
    }

    /// Expensive cards are stronger, but only if they can be cast soon.
    private static func value (ofOffered card: Card, budget: Int) -> Int {
        card.manaCost <= budget ? card.manaCost * 2 : card.manaCost
    }

    // MARK: Evaluation

    /// How good the position is for `side`, assuming it is about to end its turn.
    static func evaluate (_ match: Match, for side: Side) -> Double {
        if let winner = match.winner { return winner == side ? 100_000 : -100_000 }
        let me = match [side], them = match [side.other]

        var score = healthValue (me.health) - healthValue (them.health)
        score += boardValue (match, side) - boardValue (match, side.other)
        score += 2.6 * Double (min (me.hand.filter { !$0.isToken }.count, 8))

        // Heroes can only be attacked across an empty board.
        let incoming = threat (match, side.other)
        if me.board.isEmpty {
            score -= 1.2 * Double (incoming)
            if incoming >= me.health { score -= 400 }
        } else {
            score += 3
        }
        if them.board.isEmpty { score += 3 }
        return score
    }

    /// Health matters more the less of it there is.
    private static func healthValue (_ health: Int) -> Double {
        let h = Double (max (0, health))
        return 2.0 * min (h, 10) + 1.0 * min (max (h - 10, 0), 10) + 0.45 * max (h - 20, 0)
    }

    private static func threat (_ match: Match, _ side: Side) -> Int {
        let player = match [side]
        return player.board.indices.reduce (0) { sum, i in
            let card = player.board [i]
            if card.isBurdened { return sum }
            let attack = match.attack (side, at: i) - card.fireBonus
            return sum + attack * (card.name == "Achilles" ? 2 : 1)
        }
    }

    private static func boardValue (_ match: Match, _ side: Side) -> Double {
        let player = match [side]
        var total = 0.0
        for (i, card) in player.board.enumerated () {
            let attack = Double (match.attack (side, at: i) - card.fireBonus)
            // Damage heals at end of turn, so a wounded creature is only slightly worse.
            let health = Double (card.maxHealth) - 0.25 * Double (card.damage)
            var value = 1.6 * attack + 1.1 * health + ability (card)
            if card.isShielded { value += 3.5 }
            if card.isDipped { value += 0.5 * value }
            if card.isBurdened { value -= 1.6 * attack + 0.5 }
            total += value
        }
        return total
    }

    private static func ability (_ card: Card) -> Double {
        switch card.name {
        case "Medusa":   return 6
        case "Hades":    return 4
        case "Apollo":   return 4
        case "Poseidon": return 4
        case "Hydra":    return 4
        case "Ares":     return 2      // Most of his value already shows in the others' attack.
        case "Minotaur": return 2
        case "Leonidas": return 2
        case "Medea":    return 2
        case "Aphrodite", "Persephone", "Charybdis":  return 4
        case "Geryon":                                return card.isToken ? 1.5 : 6
        case "Hephaestus", "Scylla", "Cretan Bull":   return 3
        case "Echidna", "Hector", "Fury", "Shade":    return 2
        case "Sphinx", "Triton", "Charon", "Hippolyta", "Theseus", "Mares of Diomedes", "Nemean Lion": return 1.5
        default:         return 0
        }
    }
}
