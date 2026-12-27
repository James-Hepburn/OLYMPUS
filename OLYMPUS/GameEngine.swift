import Foundation

// The rules of OLYMPUS, and nothing else.
//
// `Match` is a plain value type with no UI, timers or networking. VS AI and online
// play both go through `Match.apply`, so a rule only ever has to be written, and
// fixed, in one place.

// MARK: - Side

/// One of the two seats at the table. In VS AI the human is always `.one`.
nonisolated enum Side: String, Codable {
    case one, two
    var other: Side { self == .one ? .two : .one }
}

// MARK: - PlayerState

nonisolated struct PlayerState: Codable, Equatable {
    var health = 30
    var mana = 0
    var maxMana = 0
    var turnsTaken = 0
    var hand: [Card] = []
    var board: [Card] = []
    var discard: [Card] = []
    var deck: [Card] = []

    func has (_ name: String) -> Bool { board.contains { $0.name == name } }

    /// `true` if the creature at `index` stands next to a Leonidas.
    func isGuardedByLeonidas (at index: Int) -> Bool {
        (index > 0 && board [index - 1].name == "Leonidas") ||
        (index < board.count - 1 && board [index + 1].name == "Leonidas")
    }
}

// MARK: - Actions

nonisolated enum Target: Equatable {
    case hero
    case creature (String)
}

/// Everything a player can do on their turn. Cards are referred to by id, never by
/// index, so an action can't hit the wrong card if the board has shifted.
nonisolated enum GameAction: Equatable {
    /// `target` is for targeted spells and Heracles. `choice` is the card picked for
    /// Odysseus or Necromancy.
    case play (cardID: String, target: Target? = nil, choice: String? = nil)
    case attack (attackerID: String, target: Target)
    case endTurn
}

/// What the player still has to choose before a card can be played.
nonisolated enum PlayRequirement: Equatable {
    case none
    case friendlyCreature
    case enemyCreature ([String])
    case enemyAny ([String])
    case pick ([Card])
    case blocked (String)
}

// MARK: - Events

/// Something that happened, used for the log, sounds and animations. Sent along with
/// the match online so the other player sees the same story.
nonisolated struct GameEvent: Codable, Equatable {
    enum Kind: String, Codable {
        case turnStarted, played, attacked, damaged, shieldBroken, died, summoned
        case heroDamaged, heroHealed, drew, burned, buffed, transformed, burdened
        case revived, blocked, won
        case returned, stolen, banished, dipped, saved, grew
        /// A Labour's twist at work. `card` holds the whole sentence.
        case labour
    }
    var kind: Kind
    /// Who did it. For damage, healing and deaths: whose hero or creature it was.
    var side: Side
    var card: String?
    var cardID: String?
    var other: String?
    var otherID: String?
    var amount: Int?

    /// The log line from `viewer`'s point of view, or `nil` if the event isn't worth a line.
    func text (for viewer: Side) -> String? {
        let mine = side == viewer
        let who = mine ? "You" : "Opponent"
        let whose = mine ? "Your" : "Enemy"
        let name = card ?? ""
        let n = amount ?? 0
        switch kind {
        case .turnStarted:  return mine ? "Your turn. You have \(n) mana." : "Opponent's turn."
        case .played:       return "\(who) played \(name)."
        case .attacked:
            if let other { return "\(whose) \(name) attacks \(other)." }
            return "\(whose) \(name) attacks \(mine ? "the enemy hero" : "you")!"
        case .damaged:      return nil
        case .shieldBroken: return "\(whose) Athena's Divine Shield absorbs the hit."
        case .died:         return "\(whose) \(name) is destroyed."
        case .summoned:     return "\(who) summoned \(n) × \(name)."
        case .heroDamaged:  return mine ? "You take \(n) damage." : "The enemy hero takes \(n) damage."
        case .heroHealed:   return mine ? "\(name) heals you for \(n)." : "\(name) heals the enemy hero for \(n)."
        case .drew:         return nil
        case .burned:       return "\(who == "You" ? "Your" : "Opponent's") hand is full. A card is discarded."
        case .buffed:       return "\(name) empowers \(other ?? "")."
        case .transformed:  return "\(whose) \(name) becomes a pig!"
        case .burdened:     return "\(whose) \(name) can't attack next turn."
        case .revived:      return "\(whose) \(name) returns from the dead!"
        case .blocked:      return "\(whose) Poseidon protects the creatures."
        case .returned:     return "\(whose) \(name) returns to \(mine ? "your" : "their") hand."
        case .stolen:       return "\(who) took control of \(name)!"
        case .banished:     return "\(whose) \(name) wanders off, back into the deck."
        case .dipped:       return "\(whose) \(name) is dipped in the Styx."
        case .saved:        return "The Styx saves \(mine ? "your" : "the enemy") \(name)!"
        case .grew:         return nil
        case .labour:       return name
        case .won:          return mine ? "Victory!" : "Defeat."
        }
    }
}

// MARK: - Match

nonisolated struct Match: Codable, Equatable {

    static let maxBoard = 7
    static let maxHand = 10
    static let maxMana = 10
    /// Going first wins about 70% of evenly matched games. One bonus mana on each of
    /// the second player's first three turns brings that down to about 53%.
    static let bonusManaTurns = 3
    /// Bumped whenever the saved format or the rules change, so mismatched app
    /// versions never play each other online.
    static let version = 4

    var version = Match.version
    var one = PlayerState ()
    var two = PlayerState ()
    var active: Side
    /// Who went second, and so gets the bonus mana.
    var second: Side
    var winner: Side?
    /// Goes up by one per action. Lets online clients ignore stale updates.
    var sequence = 0
    /// What the most recent action caused.
    var events: [GameEvent] = []

    // The Twelve Labours. The player is always `.one`.
    static let hindTurns = 10, skyTurns = 8
    /// The Labour being fought, if any.
    var labour: Int?
    /// Geryon's lost bodies, or the creatures Cerberus has sent back.
    var labourCount = 0
    /// What the player has done so far, for the stars.
    var tally: [String: Int] = [:]

    /// Deals a new match: four cards each, and `first` starts.
    /// Decks are shuffled unless they are given, top card first.
    init (first: Side = .one, decks: (one: [Card], two: [Card])? = nil) {
        active = first
        second = first.other
        one.deck = decks?.one ?? Card.newDeck ()
        two.deck = decks?.two ?? Card.newDeck ()
        draw (4, for: first)
        draw (4, for: first.other)
        beginTurn ()
    }

    subscript (side: Side) -> PlayerState {
        get { side == .one ? one : two }
        set { if side == .one { one = newValue } else { two = newValue } }
    }

    // MARK: Queries

    /// Mana `side` needs to play `card`, including Medea's discount and the Sphinx's toll.
    func cost (of card: Card, for side: Side) -> Int {
        guard card.type == .spell else { return card.manaCost }
        return max (0, card.manaCost - (self [side].has ("Medea") ? 1 : 0) + (self [side.other].has ("Sphinx") ? 1 : 0))
    }

    /// Attack of the creature at `index`, including every bonus and aura.
    func attack (_ side: Side, at index: Int) -> Int {
        let board = self [side].board, card = board [index]
        var total = (card.attack ?? 0) + card.fireBonus + card.attackBonus
        for other in board where other.id != card.id {
            if other.name == "Ares" { total += 1 }
            if other.name == "Echidna" && card.type == .monster { total += 1 }
        }
        if self [side.other].has ("Aphrodite") { total -= 1 }
        return max (0, total)
    }

    /// Whether `card` can attack on the turn it arrives on `side`'s board.
    private func charges (_ card: Card, side: Side) -> Bool {
        ["Perseus", "Atalanta", "Pegasus"].contains (card.name) || (card.type == .hero && self [side].has ("Hippolyta"))
    }

    /// The creatures on `side` that the other player's spells can affect.
    private func open (toSpellsOn side: Side) -> [Card] {
        // Poseidon shields his whole side. The Nemean Lion looks after himself.
        self [side].has ("Poseidon") ? [] : self [side].board.filter { $0.name != "Nemean Lion" }
    }

    /// What `side` must choose to play `card`, or why the card can't be played now.
    func requirement (for card: Card, side: Side) -> PlayRequirement {
        let me = self [side], them = self [side.other]
        guard me.mana >= cost (of: card, for: side) else { return .blocked ("Not enough mana for \(card.name).") }
        if card.isCreature && me.board.count >= Match.maxBoard { return .blocked ("Your board is full.") }

        let spellTargets = open (toSpellsOn: side.other).map (\.id)
        let protected = PlayRequirement.blocked (them.has ("Poseidon") ? "Poseidon protects the enemy creatures." : "The Nemean Lion can't be affected by spells.")

        switch card.name {
        case "Prometheus's Fire", "Shield of Sparta", "River Styx":
            return me.board.isEmpty ? .blocked ("You have no creatures to target.") : .friendlyCreature
        case "Curse of Circe", "Sisyphus's Burden", "Whirlpool":
            if them.board.isEmpty { return .blocked ("There are no enemy creatures.") }
            if spellTargets.isEmpty { return protected }
            return .enemyCreature (spellTargets)
        case "Lightning Bolt":
            return .enemyAny (spellTargets)
        case "Poseidon's Tide":
            if them.board.isEmpty { return .blocked ("There are no enemy creatures.") }
            return spellTargets.isEmpty ? protected : .none
        case "Heracles's Leash":
            if me.board.count >= Match.maxBoard { return .blocked ("Your board is full.") }
            let tame = them.board.indices.filter { attack (side.other, at: $0) <= 2 }.map { them.board [$0].id }.filter (spellTargets.contains)
            return tame.isEmpty ? .blocked ("No enemy creature has 2 or less attack.") : .enemyCreature (tame)
        case "River Alpheus":
            return me.board.isEmpty && spellTargets.isEmpty ? .blocked ("There are no creatures to return.") : .none
        case "Artemis", "Thanatos", "Siren":
            return them.board.isEmpty ? .none : .enemyCreature (them.board.map (\.id))
        case "Orpheus":
            let small = me.discard.filter { $0.isCreature && $0.manaCost <= 3 }
            return small.isEmpty ? .none : .pick (small)
        case "Trojan Horse", "Hydra's Lair":
            return me.board.count >= Match.maxBoard ? .blocked ("Your board is full.") : .none
        case "Necromancy":
            if me.board.count >= Match.maxBoard { return .blocked ("Your board is full.") }
            let fallen = me.discard.filter (\.isCreature)
            return fallen.isEmpty ? .blocked ("No creatures in your discard pile.") : .pick (fallen)
        case "Heracles":
            let weak = them.board.filter { $0.currentHealth <= 2 }.map (\.id)
            return weak.isEmpty ? .none : .enemyCreature (weak)
        case "Odysseus":
            let top = Array (me.deck.prefix (2))
            return top.isEmpty ? .none : .pick (top)
        default:
            return .none
        }
    }

    /// Everything the given attacker may legally attack.
    func attackTargets (for attackerID: String, side: Side) -> [Target] {
        guard winner == nil, side == active,
              let attacker = self [side].board.first (where: { $0.id == attackerID }),
              attacker.canAttack else { return [] }
        let enemies = self [side.other].board
        if enemies.isEmpty { return [.hero] }
        let taunts = attacker.name == "Griffin" ? [] : enemies.filter { ["Minotaur", "Hector"].contains ($0.name) || (labour == 1 && $0.name == "Nemean Lion") }
        return (taunts.isEmpty ? enemies : taunts).map { .creature ($0.id) }
    }

    /// Every legal action for the active player. `endTurn` is always last.
    func legalActions () -> [GameAction] {
        guard winner == nil else { return [] }
        let me = self [active]
        var actions: [GameAction] = []
        for card in me.hand {
            switch requirement (for: card, side: active) {
            case .blocked:                 break
            case .none:                    actions.append (.play (cardID: card.id))
            case .friendlyCreature:        actions += me.board.map { .play (cardID: card.id, target: .creature ($0.id)) }
            case .enemyCreature (let ids): actions += ids.map { .play (cardID: card.id, target: .creature ($0)) }
            case .enemyAny (let ids):
                actions += ids.map { .play (cardID: card.id, target: .creature ($0)) }
                actions.append (.play (cardID: card.id, target: .hero))
            case .pick (let cards):        actions += cards.map { .play (cardID: card.id, choice: $0.id) }
            }
        }
        for creature in me.board {
            actions += attackTargets (for: creature.id, side: active).map { .attack (attackerID: creature.id, target: $0) }
        }
        actions.append (.endTurn)
        return actions
    }

    // MARK: Applying actions

    /// Performs `action` for the active player. Returns `false`, changing nothing, if
    /// the action is illegal.
    @discardableResult
    mutating func apply (_ action: GameAction) -> Bool {
        guard winner == nil else { return false }
        let before = events
        events = []
        let arrived = labour == 4 || labour == 9 ? Set ((one.board + two.board).map (\.id)) : []
        let done: Bool
        switch action {
        case .play (let cardID, let target, let choice): done = play (cardID, target: target, choice: choice)
        case .attack (let attackerID, let target):       done = attack (attackerID, target: target)
        case .endTurn:                                   endTurn (); done = true
        }
        guard done else { events = before; return false }
        if labour != nil { finishLabourAction (action, arrived: arrived) }
        checkWinner ()
        sequence += 1
        return true
    }

    /// Slows or speeds up new creatures, and counts what matters for the stars.
    private mutating func finishLabourAction (_ action: GameAction, arrived: Set<String>) {
        if labour == 4 {
            for side in [Side.one, .two] {
                for i in self [side].board.indices where !arrived.contains (self [side].board [i].id) {
                    // Creatures that would normally charge just rest the usual turn.
                    let charges = self [side].board [i].canAttack && action != .endTurn
                    self [side].board [i].canAttack = false
                    if charges { continue }
                    if side == active && action != .endTurn { self [side].board [i].isSnowed = true } else { self [side].board [i].isBurdened = true }
                }
            }
        }
        if labour == 9 && active == .two {
            for i in two.board.indices where !arrived.contains (two.board [i].id) { two.board [i].canAttack = true }
        }
        func count (_ key: String) { tally [key, default: 0] += 1 }
        let turn = one.turnsTaken
        for event in events {
            switch (event.kind, event.side) {
            case (.played, .one):
                if event.card == "Filth" { if turn <= 5 { count ("filth 5") } }
                else if let card = Card.named (event.card ?? "") { count (card.type.rawValue) }
            case (.died, .one): count ("lost")
            case (.died, .two):
                count ("killed"); count ("killed \(event.card ?? "")")
                if event.card == "Stymphalian Birds" && turn <= 4 { count ("birds 4") }
            default: break
            }
        }
    }

    /// Ends the match because `side` quit or disconnected.
    mutating func forfeit (by side: Side) {
        guard winner == nil else { return }
        winner = side.other
        events = [GameEvent (kind: .won, side: side.other)]
        sequence += 1
    }

    // MARK: Turns

    private mutating func endTurn () {
        // Before wounds heal, so Charybdis can finish off what was hurt this turn.
        for _ in self [active].board.filter ({ $0.name == "Charybdis" }) {
            for i in self [active.other].board.indices { damage (active.other, i, by: 1) }
        }
        removeDead ()
        for smith in self [active].board where smith.name == "Hephaestus" {
            guard let i = self [active].board.indices.filter ({ self [active].board [$0].id != smith.id }).randomElement () else { continue }
            self [active].board [i].healthBonus += 1
            logGrowth (active, i)
        }
        for side in [active, active.other] {
            for i in self [side].board.indices {
                self [side].board [i].damage = 0
                self [side].board [i].fireBonus = 0
            }
        }
        for i in self [active].board.indices {
            self [active].board [i].canAttack = false
            // The turn it was meant to sit out is now over.
            self [active].board [i].isBurdened = self [active].board [i].isSnowed
            self [active].board [i].isSnowed = false
        }
        active = active.other
        beginTurn ()
    }

    private mutating func beginTurn () {
        self [active].turnsTaken += 1
        let turn = self [active].turnsTaken
        let bonus = active == second && turn <= Match.bonusManaTurns && [nil, 5, 8, 11].contains (labour) ? 1 : 0
        self [active].maxMana = min (turn + bonus, Match.maxMana) - (labour == 11 && active == .one ? 1 : 0)
        self [active].mana = self [active].maxMana
        for i in self [active].board.indices {
            // The Nemean Lion of the first Labour only guards.
            if labour == 1 && self [active].board [i].isToken && self [active].board [i].name == "Nemean Lion" { continue }
            self [active].board [i].canAttack = !self [active].board [i].isBurdened
        }
        events.append (GameEvent (kind: .turnStarted, side: active, amount: self [active].mana))
        draw (1, for: active)
        if labour == 2 && active == .two { summon (1, Card.hydraHead, side: .two) }
        for i in self [active].board.indices where self [active].board [i].name == "Cretan Bull" {
            self [active].board [i].attackBonus += 1
            logGrowth (active, i)
        }
        if self [active].has ("Persephone"), let card = self [active].discard.filter (\.isCreature).randomElement () {
            self [active].discard.removeAll { $0.id == card.id }
            addToHand (card, side: active)
            events.append (GameEvent (kind: .returned, side: active, card: card.name, cardID: card.id))
        }
        if self [active].has ("Apollo") { heal (2, side: active, source: "Apollo") }
    }

    private mutating func draw (_ count: Int, for side: Side) {
        for _ in 0..<count {
            if self [side].deck.isEmpty {
                self [side].deck = self [side].discard.shuffled ()
                self [side].discard = []
            }
            guard !self [side].deck.isEmpty else { return }
            let card = self [side].deck.removeFirst ()
            addToHand (card, side: side)
        }
    }

    private mutating func addToHand (_ card: Card, side: Side) {
        if self [side].hand.count < Match.maxHand {
            self [side].hand.append (card)
            events.append (GameEvent (kind: .drew, side: side))
        } else {
            self [side].discard.append (card)
            events.append (GameEvent (kind: .burned, side: side))
        }
    }

    // MARK: Playing cards

    private mutating func play (_ cardID: String, target: Target?, choice: String?) -> Bool {
        let me = active, them = active.other
        guard let handIndex = self [me].hand.firstIndex (where: { $0.id == cardID }) else { return false }
        let card = self [me].hand [handIndex]

        // Validate everything before touching any state.
        var targetIndex: Int?
        func index (of target: Target?, on side: Side, in allowed: [String]) -> Int? {
            guard case .creature (let id)? = target, allowed.contains (id) else { return nil }
            return self [side].board.firstIndex { $0.id == id }
        }
        var picked: Card?
        switch requirement (for: card, side: me) {
        case .blocked: return false
        case .none:    break
        case .friendlyCreature:
            targetIndex = index (of: target, on: me, in: self [me].board.map (\.id))
            if targetIndex == nil { return false }
        case .enemyCreature (let ids):
            targetIndex = index (of: target, on: them, in: ids)
            if targetIndex == nil { return false }
        case .enemyAny (let ids):
            targetIndex = index (of: target, on: them, in: ids)
            if targetIndex == nil && target != .hero { return false }
        case .pick (let cards):
            picked = cards.first { $0.id == choice }
            if picked == nil { return false }
        }

        self [me].mana -= cost (of: card, for: me)
        self [me].hand.remove (at: handIndex)
        events.append (GameEvent (kind: .played, side: me, card: card.name, cardID: card.id))

        if card.isCreature {
            var creature = card.fresh ()
            creature.canAttack = charges (card, side: me)
            self [me].board.append (creature)
        }

        switch card.name {

        // Creatures with an effect when played
        case "Zeus":
            for i in self [them].board.indices { damage (them, i, by: 2) }
            removeDead ()
        case "Cerberus":
            summon (2, Card.cerberusHead, side: me)
        case "Heracles":
            if let t = targetIndex {
                // Goes through the normal death path so Hydra, Hades and tokens all behave.
                self [them].board [t].damage = self [them].board [t].maxHealth
                removeDead ()
            }
        case "Odysseus":
            if let picked {
                let top = self [me].deck.prefix (2)
                self [me].deck.removeFirst (top.count)
                addToHand (picked, side: me)
                self [me].discard += top.filter { $0.id != picked.id }
            }

        case "Hermes", "Ceryneian Hind":
            draw (1, for: me)
        case "Artemis":
            if let t = targetIndex { damage (them, t, by: 3); removeDead () }
        case "Dionysus":
            if let t = self [them].board.indices.randomElement () {
                let guest = self [them].board.remove (at: t), home = guest.owner ?? them
                if !guest.isToken {
                    self [home].deck.insert (guest.fresh (), at: Int.random (in: 0...self [home].deck.count))
                }
                events.append (GameEvent (kind: .banished, side: them, card: guest.name, cardID: guest.id))
            }
        case "Hera":
            for i in self [me].board.indices where self [me].board [i].type == .god && self [me].board [i].id != card.id {
                self [me].board [i].healthBonus += 2
                logGrowth (me, i)
            }
        case "Orpheus":
            if let picked {
                self [me].discard.removeAll { $0.id == picked.id }
                addToHand (picked, side: me)
                events.append (GameEvent (kind: .returned, side: me, card: picked.name, cardID: picked.id))
            }
        case "Jason":
            draw (min (2, self [me].board.filter { $0.type == .hero && $0.id != card.id }.count), for: me)
        case "Chimera":
            if let t = self [them].board.indices.randomElement () { damage (them, t, by: 2); removeDead () }
        case "Thanatos":
            if let t = targetIndex {
                self [them].board [t].damage = self [them].board [t].maxHealth
                removeDead ()
            }
        case "Siren":
            if let t = targetIndex { burden (them, t) }
        case "Stymphalian Birds":
            summon (1, Card.bird, side: me)

        // Spells
        case "Lightning Bolt":
            if let t = targetIndex { damage (them, t, by: 3 + spellPower); removeDead () }
            else { damageHero (them, by: 3 + spellPower) }
        case "Poseidon's Tide":
            let hit = Set (open (toSpellsOn: them).map (\.id))
            for i in self [them].board.indices where hit.contains (self [them].board [i].id) { damage (them, i, by: 2 + spellPower) }
            removeDead ()
        case "River Styx":
            self [me].board [targetIndex!].isDipped = true
            events.append (GameEvent (kind: .dipped, side: me, card: self [me].board [targetIndex!].name, cardID: self [me].board [targetIndex!].id))
        case "Whirlpool":
            sendHome (them, self [them].board [targetIndex!].id)
        case "River Alpheus":
            for creature in open (toSpellsOn: them) { sendHome (them, creature.id) }
            for creature in self [me].board { sendHome (me, creature.id) }
        case "Hydra's Lair":
            summon (2, Card.hydraHead, side: me)
        case "Golden Apple":
            heal (3, side: me, source: card.name)
            draw (1, for: me)
        case "Heracles's Leash":
            var prize = self [them].board.remove (at: targetIndex!)
            let home = prize.owner ?? them
            prize.owner = home == me ? nil : home
            prize.canAttack = false
            self [me].board.append (prize)
            events.append (GameEvent (kind: .stolen, side: me, card: prize.name, cardID: prize.id))
        case "Trojan Horse":
            summon (3, Card.soldier, side: me)
        case "Oracle's Vision":
            draw (2, for: me)
        case "Olympian Blessing":
            heal (5, side: me, source: card.name)
        case "Prometheus's Fire":
            self [me].board [targetIndex!].fireBonus += 2
            logBuff (card, targetIndex!)
        case "Shield of Sparta":
            self [me].board [targetIndex!].healthBonus += 3
            logBuff (card, targetIndex!)
        case "Curse of Circe":
            let victim = self [them].board [targetIndex!]
            var pig = Card.pig ()
            pig.isBurdened = victim.isBurdened
            self [them].board [targetIndex!] = pig
            if !victim.isToken { self [victim.owner ?? them].discard.append (victim.fresh ()) }
            events.append (GameEvent (kind: .transformed, side: them, card: victim.name, cardID: pig.id))
        case "Sisyphus's Burden":
            burden (them, targetIndex!)
        case "Necromancy":
            if let picked {
                self [me].discard.removeAll { $0.id == picked.id }
                var revived = picked.fresh ()
                revived.canAttack = charges (revived, side: me)
                self [me].board.append (revived)
                events.append (GameEvent (kind: .revived, side: me, card: revived.name, cardID: revived.id))
            }
        default:
            break
        }

        if !card.isCreature && !card.isToken { self [me].discard.append (card.fresh ()) }
        return true
    }

    /// Triton makes damage spells stronger.
    private var spellPower: Int { self [active].board.filter { $0.name == "Triton" }.count }

    private mutating func burden (_ side: Side, _ index: Int) {
        self [side].board [index].isBurdened = true
        let victim = self [side].board [index]
        events.append (GameEvent (kind: .burdened, side: side, card: victim.name, cardID: victim.id))
    }

    /// Returns a creature to its owner's hand. Tokens vanish.
    private mutating func sendHome (_ side: Side, _ id: String) {
        guard let i = self [side].board.firstIndex (where: { $0.id == id }) else { return }
        let card = self [side].board.remove (at: i), home = card.owner ?? side
        events.append (GameEvent (kind: .returned, side: home, card: card.name, cardID: card.id))
        if !card.isToken { addToHand (card.fresh (), side: home) }
    }

    private mutating func logGrowth (_ side: Side, _ index: Int) {
        let creature = self [side].board [index]
        events.append (GameEvent (kind: .grew, side: side, card: creature.name, cardID: creature.id))
    }

    private mutating func logBuff (_ card: Card, _ index: Int) {
        let creature = self [active].board [index]
        events.append (GameEvent (kind: .buffed, side: active, card: card.name, other: creature.name, otherID: creature.id))
    }

    private mutating func summon (_ count: Int, _ make: () -> Card, side: Side) {
        let room = min (count, Match.maxBoard - self [side].board.count)
        guard room > 0 else { return }
        var name = ""
        for _ in 0..<room {
            let token = make ()
            name = token.name
            self [side].board.append (token)
        }
        events.append (GameEvent (kind: .summoned, side: side, card: name, amount: room))
    }

    // MARK: Combat

    private mutating func attack (_ attackerID: String, target: Target) -> Bool {
        let me = active, them = active.other
        guard attackTargets (for: attackerID, side: me).contains (target),
              let a = self [me].board.firstIndex (where: { $0.id == attackerID }) else { return false }
        let attacker = self [me].board [a]
        self [me].board [a].canAttack = false

        // Achilles deals double. The double damage he takes is handled in `damage`.
        // Theseus deals double to monsters.
        func strength (_ side: Side, _ index: Int, against foe: Card?) -> Int {
            let name = self [side].board [index].name
            return attack (side, at: index) * (name == "Achilles" || (name == "Theseus" && foe?.type == .monster) ? 2 : 1)
        }

        guard case .creature (let defenderID) = target,
              let d = self [them].board.firstIndex (where: { $0.id == defenderID }) else {
            events.append (GameEvent (kind: .attacked, side: me, card: attacker.name, cardID: attacker.id))
            damageHero (them, by: strength (me, a, against: nil))
            return true
        }

        let defender = self [them].board [d]
        events.append (GameEvent (kind: .attacked, side: me, card: attacker.name, cardID: attacker.id,
                                  other: defender.name, otherID: defender.id))

        let power = strength (me, a, against: defender), counter = strength (them, d, against: attacker)
        // A raised Divine Shield cancels the whole exchange when Athena defends.
        let exchangeCancelled = defender.isShielded

        damage (them, d, by: power, inCombat: true)
        if defender.name == "Medusa" {
            self [me].board [a].damage = self [me].board [a].maxHealth
        } else if !exchangeCancelled {
            damage (me, a, by: counter, inCombat: true)
        }
        if attacker.name == "Scylla" {
            for i in self [them].board.indices where i != d { damage (them, i, by: 1) }
        }
        func dies (_ card: Card) -> Bool { card.currentHealth <= 0 && !card.isDipped }
        if attacker.name == "Mares of Diomedes" && dies (self [them].board [d]) { heal (2, side: me, source: attacker.name) }
        if defender.name == "Mares of Diomedes" && dies (self [me].board [a]) { heal (2, side: them, source: defender.name) }
        removeDead ()
        return true
    }

    /// The single place creatures take damage: shields, Achilles and Leonidas all apply here.
    private mutating func damage (_ side: Side, _ index: Int, by amount: Int, inCombat: Bool = false) {
        guard amount > 0 else { return }
        let card = self [side].board [index]
        if card.isShielded {
            self [side].board [index].isShielded = false
            events.append (GameEvent (kind: .shieldBroken, side: side, card: card.name, cardID: card.id))
            return
        }
        var total = card.name == "Achilles" ? amount * 2 : amount
        if inCombat && self [side].isGuardedByLeonidas (at: index) { total = max (1, total / 2) }
        self [side].board [index].damage += total
        events.append (GameEvent (kind: .damaged, side: side, card: card.name, cardID: card.id, amount: total))
    }

    private mutating func damageHero (_ side: Side, by amount: Int) {
        self [side].health = max (0, self [side].health - amount)
        events.append (GameEvent (kind: .heroDamaged, side: side, amount: amount))
    }

    private mutating func heal (_ amount: Int, side: Side, source: String) {
        self [side].health += amount
        events.append (GameEvent (kind: .heroHealed, side: side, card: source, amount: amount))
    }

    /// Removes dead creatures from both boards at once, then fires death effects.
    private mutating func removeDead () {
        for side in [active, active.other] {
            for i in self [side].board.indices where self [side].board [i].currentHealth <= 0 && self [side].board [i].isDipped {
                self [side].board [i].isDipped = false
                self [side].board [i].damage = self [side].board [i].maxHealth - 1
                events.append (GameEvent (kind: .saved, side: side, card: self [side].board [i].name, cardID: self [side].board [i].id))
            }
        }
        let dead = [active, active.other].map { side in
            (side: side, cards: self [side].board.filter { $0.currentHealth <= 0 })
        }
        var returning: [Card] = []
        for (side, cards) in dead where !cards.isEmpty {
            self [side].board.removeAll { $0.currentHealth <= 0 }
            for card in cards {
                events.append (GameEvent (kind: .died, side: side, card: card.name, cardID: card.id))
                if labour == 12 && side == .two && labourCount < 3 && card.owner == nil {
                    labourCount += 1
                    returning.append (card.fresh ())
                } else if !card.isToken { self [card.owner ?? side].discard.append (card.fresh ()) }
            }
        }
        for card in returning {
            two.board.append (card)
            events.append (GameEvent (kind: .revived, side: .two, card: card.name, cardID: card.id))
        }
        for (side, cards) in dead where !cards.isEmpty {
            // Hades has to survive the exchange to collect.
            if labour == 8 && side == .one { heal (cards.count * 2, side: .two, source: "Diomedes") }
            if self [side.other].has ("Hades") { heal (cards.count * 2, side: side.other, source: "Hades") }
            for i in self [side].board.indices {
                switch self [side].board [i].name {
                case "Charon": heal (cards.count, side: side, source: "Charon")
                case "Fury":   self [side].board [i].attackBonus += cards.count; logGrowth (side, i)
                default:       break
                }
            }
            for card in cards {
                switch card.name {
                case "Hydra":  summon (2, Card.hydraHead, side: side)
                case "Geryon": if (card.attack ?? 0) > 2 { summon (1, { Card.geryon ((card.attack ?? 0) - 1) }, side: side) }
                case "Shade":  draw (1, for: side)
                default:       break
                }
            }
        }
    }

    private mutating func checkWinner () {
        if labour == 10 && two.health <= 0 && one.health > 0 && labourCount < 2 {
            labourCount += 1
            two.health = 12
            events.append (GameEvent (kind: .labour, side: .two, card: "Geryon falls, and his \(labourCount == 1 ? "second" : "last") body stands up!"))
        }
        if self [active.other].health <= 0 { winner = active }
        else if self [active].health <= 0 { winner = active.other }
        else if labour == 3 && active == .two && one.turnsTaken >= Match.hindTurns {
            winner = .two
            events.append (GameEvent (kind: .labour, side: .two, card: "The hind escapes into the hills."))
        } else if labour == 11 && one.turnsTaken > Match.skyTurns {
            winner = .one
            events.append (GameEvent (kind: .labour, side: .two, card: "Atlas takes back the sky. You kept it up!"))
        }
        if let winner { events.append (GameEvent (kind: .won, side: winner)) }
    }
}
