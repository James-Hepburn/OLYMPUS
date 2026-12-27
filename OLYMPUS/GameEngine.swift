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

    init () {}

    /// Firebase drops empty arrays, so every field needs a default when decoding.
    init (from decoder: Decoder) throws {
        let c = try decoder.container (keyedBy: CodingKeys.self)
        health     = try c.decodeIfPresent (Int.self,    forKey: .health)     ?? 30
        mana       = try c.decodeIfPresent (Int.self,    forKey: .mana)       ?? 0
        maxMana    = try c.decodeIfPresent (Int.self,    forKey: .maxMana)    ?? 0
        turnsTaken = try c.decodeIfPresent (Int.self,    forKey: .turnsTaken) ?? 0
        hand       = try c.decodeIfPresent ([Card].self, forKey: .hand)       ?? []
        board      = try c.decodeIfPresent ([Card].self, forKey: .board)      ?? []
        discard    = try c.decodeIfPresent ([Card].self, forKey: .discard)    ?? []
        deck       = try c.decodeIfPresent ([Card].self, forKey: .deck)       ?? []
    }

    func has (_ name: String) -> Bool { board.contains { $0.name == name } }

    /// Mana needed to play `card`, including Medea's discount.
    func cost (of card: Card) -> Int {
        card.type == .spell && has ("Medea") ? max (0, card.manaCost - 1) : card.manaCost
    }

    /// Attack of the creature at `index`, including Prometheus's Fire and Ares's aura.
    func attack (at index: Int) -> Int {
        let card = board [index]
        let aura = board.contains { $0.name == "Ares" && $0.id != card.id } ? 1 : 0
        return (card.attack ?? 0) + card.fireBonus + aura
    }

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
    static let version = 3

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

    /// Deals a new match: four cards each, and `first` starts.
    init (first: Side = .one) {
        active = first
        second = first.other
        one.deck = Card.newDeck ()
        two.deck = Card.newDeck ()
        draw (4, for: first)
        draw (4, for: first.other)
        beginTurn ()
    }

    init (from decoder: Decoder) throws {
        let c = try decoder.container (keyedBy: CodingKeys.self)
        version  = try c.decodeIfPresent (Int.self, forKey: .version) ?? 0
        one      = try c.decode (PlayerState.self, forKey: .one)
        two      = try c.decode (PlayerState.self, forKey: .two)
        active   = try c.decode (Side.self, forKey: .active)
        second   = try c.decode (Side.self, forKey: .second)
        winner   = try c.decodeIfPresent (Side.self, forKey: .winner)
        sequence = try c.decodeIfPresent (Int.self, forKey: .sequence) ?? 0
        events   = try c.decodeIfPresent ([GameEvent].self, forKey: .events) ?? []
    }

    subscript (side: Side) -> PlayerState {
        get { side == .one ? one : two }
        set { if side == .one { one = newValue } else { two = newValue } }
    }

    // MARK: Queries

    /// What `side` must choose to play `card`, or why the card can't be played now.
    func requirement (for card: Card, side: Side) -> PlayRequirement {
        let me = self [side], them = self [side.other]
        guard me.mana >= me.cost (of: card) else { return .blocked ("Not enough mana for \(card.name).") }
        if card.isCreature && me.board.count >= Match.maxBoard { return .blocked ("Your board is full.") }

        // Poseidon shields his whole side from enemy spells.
        let spellTargets = them.has ("Poseidon") ? [] : them.board.map (\.id)

        switch card.name {
        case "Prometheus's Fire", "Shield of Sparta":
            return me.board.isEmpty ? .blocked ("You have no creatures to target.") : .friendlyCreature
        case "Curse of Circe", "Sisyphus's Burden":
            if them.board.isEmpty { return .blocked ("There are no enemy creatures.") }
            if spellTargets.isEmpty { return .blocked ("Poseidon protects the enemy creatures.") }
            return .enemyCreature (spellTargets)
        case "Lightning Bolt":
            return .enemyAny (spellTargets)
        case "Poseidon's Tide":
            if them.board.isEmpty { return .blocked ("There are no enemy creatures.") }
            return spellTargets.isEmpty ? .blocked ("Poseidon protects the enemy creatures.") : .none
        case "Trojan Horse":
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
        let taunts = enemies.filter { $0.name == "Minotaur" }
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
        let done: Bool
        switch action {
        case .play (let cardID, let target, let choice): done = play (cardID, target: target, choice: choice)
        case .attack (let attackerID, let target):       done = attack (attackerID, target: target)
        case .endTurn:                                   endTurn (); done = true
        }
        guard done else { events = before; return false }
        checkWinner ()
        sequence += 1
        return true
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
        for side in [active, active.other] {
            for i in self [side].board.indices {
                self [side].board [i].damage = 0
                self [side].board [i].fireBonus = 0
            }
        }
        for i in self [active].board.indices {
            self [active].board [i].canAttack = false
            // The turn it was meant to sit out is now over.
            self [active].board [i].isBurdened = false
        }
        active = active.other
        beginTurn ()
    }

    private mutating func beginTurn () {
        self [active].turnsTaken += 1
        let turn = self [active].turnsTaken
        let bonus = active == second && turn <= Match.bonusManaTurns ? 1 : 0
        self [active].maxMana = min (turn + bonus, Match.maxMana)
        self [active].mana = self [active].maxMana
        for i in self [active].board.indices {
            self [active].board [i].canAttack = !self [active].board [i].isBurdened
        }
        events.append (GameEvent (kind: .turnStarted, side: active, amount: self [active].mana))
        draw (1, for: active)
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

        self [me].mana -= self [me].cost (of: card)
        self [me].hand.remove (at: handIndex)
        events.append (GameEvent (kind: .played, side: me, card: card.name, cardID: card.id))

        if card.isCreature {
            var creature = card.fresh ()
            creature.canAttack = card.name == "Perseus"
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

        // Spells
        case "Lightning Bolt":
            if let t = targetIndex { damage (them, t, by: 3); removeDead () }
            else { damageHero (them, by: 3) }
        case "Poseidon's Tide":
            for i in self [them].board.indices { damage (them, i, by: 2) }
            removeDead ()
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
            if !victim.isToken { self [them].discard.append (victim.fresh ()) }
            events.append (GameEvent (kind: .transformed, side: them, card: victim.name, cardID: pig.id))
        case "Sisyphus's Burden":
            self [them].board [targetIndex!].isBurdened = true
            let victim = self [them].board [targetIndex!]
            events.append (GameEvent (kind: .burdened, side: them, card: victim.name, cardID: victim.id))
        case "Necromancy":
            if let picked {
                self [me].discard.removeAll { $0.id == picked.id }
                var revived = picked.fresh ()
                revived.canAttack = revived.name == "Perseus"
                self [me].board.append (revived)
                events.append (GameEvent (kind: .revived, side: me, card: revived.name, cardID: revived.id))
            }
        default:
            break
        }

        if !card.isCreature { self [me].discard.append (card.fresh ()) }
        return true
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
        let power = self [me].attack (at: a) * (attacker.name == "Achilles" ? 2 : 1)

        guard case .creature (let defenderID) = target,
              let d = self [them].board.firstIndex (where: { $0.id == defenderID }) else {
            events.append (GameEvent (kind: .attacked, side: me, card: attacker.name, cardID: attacker.id))
            damageHero (them, by: power)
            return true
        }

        let defender = self [them].board [d]
        events.append (GameEvent (kind: .attacked, side: me, card: attacker.name, cardID: attacker.id,
                                  other: defender.name, otherID: defender.id))

        let counter = self [them].attack (at: d) * (defender.name == "Achilles" ? 2 : 1)
        // A raised Divine Shield cancels the whole exchange when Athena defends.
        let exchangeCancelled = defender.isShielded

        damage (them, d, by: power, inCombat: true)
        if defender.name == "Medusa" {
            self [me].board [a].damage = self [me].board [a].maxHealth
        } else if !exchangeCancelled {
            damage (me, a, by: counter, inCombat: true)
        }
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
        self [side].health -= amount
        events.append (GameEvent (kind: .heroDamaged, side: side, amount: amount))
    }

    private mutating func heal (_ amount: Int, side: Side, source: String) {
        self [side].health += amount
        events.append (GameEvent (kind: .heroHealed, side: side, card: source, amount: amount))
    }

    /// Removes dead creatures from both boards at once, then fires death effects.
    private mutating func removeDead () {
        let dead = [active, active.other].map { side in
            (side: side, cards: self [side].board.filter { $0.currentHealth <= 0 })
        }
        for (side, cards) in dead where !cards.isEmpty {
            self [side].board.removeAll { $0.currentHealth <= 0 }
            for card in cards {
                events.append (GameEvent (kind: .died, side: side, card: card.name, cardID: card.id))
                if !card.isToken { self [side].discard.append (card.fresh ()) }
            }
        }
        for (side, cards) in dead where !cards.isEmpty {
            // Hades has to survive the exchange to collect.
            if self [side.other].has ("Hades") { heal (cards.count * 2, side: side.other, source: "Hades") }
            for card in cards where card.name == "Hydra" { summon (2, Card.hydraHead, side: side) }
        }
    }

    private mutating func checkWinner () {
        if self [active.other].health <= 0 { winner = active }
        else if self [active].health <= 0 { winner = active.other }
        if let winner { events.append (GameEvent (kind: .won, side: winner)) }
    }
}
