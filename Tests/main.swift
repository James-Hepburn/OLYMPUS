// Rules, AI and matchmaking tests. No simulator needed. From the project folder:
//   sh Tests/run.sh
import Foundation

var failures = 0, checks = 0
func expect (_ ok: @autoclosure () -> Bool, _ what: String, line: Int = #line) {
    checks += 1
    if !ok () { failures += 1; print ("FAIL line \(line): \(what)") }
}

// MARK: Helpers

func card (_ name: String) -> Card {
    var c = Card.allCards.first { $0.name == name }!
    c.id = UUID ().uuidString
    return c
}

/// A match with exactly these boards and hand, where everything of ours is ready.
func setup (mine: [String] = [], theirs: [String] = [], hand: [String] = [], mana: Int = 10) -> Match {
    var m = Match ()
    m.one.board = mine.map { var c = card ($0); c.canAttack = true; return c }
    m.two.board = theirs.map (card)
    m.one.hand = hand.map (card)
    m.one.mana = mana; m.one.maxMana = mana; m.one.turnsTaken = mana
    return m
}
extension Match {
    func id (_ side: Side, _ name: String) -> String { self [side].board.first { $0.name == name }!.id }
    mutating func cast (_ name: String, at target: Target? = nil, choice: String? = nil) -> Bool {
        guard let c = one.hand.first (where: { $0.name == name }) else { return false }
        return apply (.play (cardID: c.id, target: target, choice: choice))
    }
    mutating func strike (_ a: String, _ d: String) -> Bool {
        apply (.attack (attackerID: id (.one, a), target: .creature (id (.two, d))))
    }
    func names (_ side: Side) -> [String] { self [side].board.map (\.name) }
}

// MARK: Rules

func testRules () {
    do { // First turns, and the second player's bonus mana
        var m = Match ()
        expect (m.one.mana == 1 && m.one.hand.count == 5, "first player starts with 1 mana")
        m.apply (.endTurn)
        expect (m.two.mana == 2 && m.two.hand.count == 5, "second player gets a bonus mana")
        m.apply (.endTurn)
        expect (m.one.mana == 2, "mana grows by one per own turn")
        for _ in 0..<5 { m.apply (.endTurn) }
        expect (m.two.turnsTaken == 4 && m.two.mana == 4, "bonus stops after three turns")
    }
    do { // Sisyphus lasts exactly one turn
        var m = setup (theirs: ["Cyclops"], hand: ["Sisyphus's Burden"])
        let id = m.id (.two, "Cyclops")
        expect (m.cast ("Sisyphus's Burden", at: .creature (id)), "burden casts")
        m.apply (.endTurn)
        expect (!m.two.board [0].canAttack, "burdened creature can't attack")
        m.apply (.endTurn); m.apply (.endTurn)
        expect (m.two.board [0].canAttack, "burden wears off")
    }
    do { // Fire ends with the turn, Sparta stays, neither survives death
        var m = setup (mine: ["Cyclops"], theirs: ["Medusa"], hand: ["Prometheus's Fire", "Shield of Sparta"])
        let id = m.id (.one, "Cyclops")
        expect (m.cast ("Prometheus's Fire", at: .creature (id)) && m.attack (.one, at: 0) == 5, "fire +2")
        expect (m.cast ("Shield of Sparta", at: .creature (id)) && m.one.board [0].currentHealth == 5, "sparta +3")
        var n = m; n.apply (.endTurn)
        expect (n.attack (.one, at: 0) == 3 && n.one.board [0].currentHealth == 5, "fire expires, sparta stays")
        expect (m.strike ("Cyclops", "Medusa"), "attack medusa")
        expect (m.one.board.isEmpty && m.two.board.isEmpty, "medusa kills attacker, 5 damage kills medusa")
        let dead = m.one.discard.first { $0.name == "Cyclops" }!
        expect (dead == dead.fresh () && dead.currentHealth == 2, "discarded card is reset")
    }
    do { // Ares aura follows Ares
        var m = setup (mine: ["Cyclops"], theirs: ["Medusa"], hand: ["Ares"])
        expect (m.cast ("Ares") && m.attack (.one, at: 0) == 4 && m.attack (.one, at: 1) == 6, "ares buffs others only")
        m.one.board [1].canAttack = true
        expect (m.strike ("Ares", "Medusa") && m.attack (.one, at: 0) == 3, "aura ends when ares dies")
    }
    do { // Heracles kills through the normal death path and exists once
        var m = setup (mine: ["Hades"], theirs: ["Hydra"], hand: ["Heracles"])
        m.two.board [0].damage = 1
        expect (m.cast ("Heracles", at: .creature (m.id (.two, "Hydra"))), "heracles targets weak creature")
        expect (m.names (.two) == ["Hydra Head", "Hydra Head"], "hydra still spawns heads")
        expect (m.one.health == 32, "hades still heals")
        expect (m.one.board.filter { $0.name == "Heracles" }.count == 1 && !m.one.discard.contains { $0.name == "Heracles" }, "heracles not duplicated")
    }
    do { // Poseidon
        var m = setup (theirs: ["Poseidon", "Harpy"], hand: ["Lightning Bolt", "Curse of Circe", "Poseidon's Tide", "Zeus"])
        m.one.mana = 20
        let harpy = Target.creature (m.id (.two, "Harpy"))
        expect (!m.cast ("Curse of Circe", at: harpy) && !m.cast ("Lightning Bolt", at: harpy) && !m.cast ("Poseidon's Tide"), "spells blocked")
        expect (m.one.mana == 20 && m.one.hand.count == 4, "blocked spells cost nothing")
        expect (m.cast ("Lightning Bolt", at: .hero) && m.two.health == 27, "hero can still be bolted")
        expect (m.cast ("Zeus") && m.names (.two) == ["Poseidon"], "zeus is not a spell")
    }
    do { // Divine Shield
        var m = setup (mine: ["Cyclops", "Heracles"], theirs: ["Athena"], hand: ["Lightning Bolt"])
        expect (m.strike ("Cyclops", "Athena") && m.two.board [0].damage == 0 && m.one.board [0].damage == 0, "shield cancels exchange")
        expect (m.strike ("Heracles", "Athena") && m.two.board [0].damage == 4 && m.one.board [1].damage == 3, "second hit lands")
        var n = setup (theirs: ["Athena"], hand: ["Lightning Bolt"])
        n.two.board [0].damage = 5
        expect (n.cast ("Lightning Bolt", at: .creature (n.id (.two, "Athena"))) && n.names (.two) == ["Athena"], "shield stops a lethal bolt")
    }
    do { // Achilles and Leonidas
        var m = setup (mine: ["Achilles"], theirs: ["Zeus"])
        expect (m.strike ("Achilles", "Zeus") && m.two.board.isEmpty && m.one.board.isEmpty, "achilles deals and takes double")
        var n = setup (mine: ["Heracles"], theirs: ["Hades", "Leonidas"])
        expect (n.strike ("Heracles", "Hades") && n.two.board [0].damage == 2, "leonidas halves combat damage")
        var h = setup (mine: ["Achilles"])
        expect (h.apply (.attack (attackerID: h.id (.one, "Achilles"), target: .hero)) && h.two.health == 20, "achilles hits hero for double")
    }
    do { // Taunt and hero access
        var m = setup (mine: ["Zeus"], theirs: ["Minotaur", "Harpy"])
        expect (!m.strike ("Zeus", "Harpy"), "minotaur taunts")
        expect (!m.apply (.attack (attackerID: m.id (.one, "Zeus"), target: .hero)), "hero protected by creatures")
        expect (m.strike ("Zeus", "Minotaur") && !m.strike ("Zeus", "Harpy"), "one attack per turn")
    }
    do { // Tokens never enter the discard pile
        var m = setup (mine: ["Zeus"], theirs: ["Hydra"], hand: ["Curse of Circe", "Cerberus"])
        expect (m.cast ("Curse of Circe", at: .creature (m.id (.two, "Hydra"))) && m.strike ("Zeus", "Pig"), "kill the pig")
        expect (m.two.discard.map (\.name) == ["Hydra"], "original discarded, pig gone")
        expect (m.cast ("Cerberus") && m.one.board.filter { $0.name == "Cerberus" }.count == 3
                && m.one.board.filter { $0.name == "Cerberus" && $0.isToken }.count == 2, "cerberus has one real card")
    }
    do { // Necromancy, Odysseus
        var m = setup (hand: ["Necromancy", "Odysseus"])
        let fallen = card ("Ares"); m.one.discard = [fallen]
        expect (!m.cast ("Necromancy") && m.cast ("Necromancy", choice: fallen.id) && m.names (.one) == ["Ares"], "revive needs a choice")
        let top = Array (m.one.deck.prefix (2)), rest = m.one.deck.count
        expect (m.cast ("Odysseus", choice: top [1].id), "odysseus picks")
        expect (m.one.hand.contains { $0.id == top [1].id } && m.one.discard.contains { $0.id == top [0].id } && m.one.deck.count == rest - 2, "kept one, discarded other")
    }
    do { // Limits, Medea, winning, Perseus
        var m = setup (mine: Array (repeating: "Harpy", count: 6), hand: ["Trojan Horse", "Harpy"])
        expect (m.cast ("Trojan Horse") && m.one.board.count == 7 && !m.cast ("Harpy"), "board holds 7")
        var h = setup (hand: Array (repeating: "Harpy", count: 10)); h.apply (.endTurn); h.apply (.endTurn)
        expect (h.one.hand.count == 10, "hand holds 10")
        var d = setup (mine: ["Medea"], hand: ["Lightning Bolt"], mana: 1); d.two.health = 3
        expect (d.cast ("Lightning Bolt", at: .hero) && d.winner == .one && !d.apply (.endTurn), "medea discount wins the game")
        var o = setup (mine: ["Zeus"]); o.two.health = 1
        expect (o.apply (.attack (attackerID: o.id (.one, "Zeus"), target: .hero)) && o.two.health == 0 && o.winner == .one, "health stops at 0")
        var p = setup (hand: ["Perseus"])
        expect (p.cast ("Perseus") && p.one.board [0].canAttack, "perseus charges")
    }
}

/// One check or more for every card added in 4.0.
func testNewCards () {
    expect (Card.allCards.count == 70 && Set (Card.allCards.map (\.name)).count == 70, "70 different cards")
    expect (Card.starterCards.count == 28 && Card.levelCards.count == 30 && Card.labourCards.count == 12, "28 + 30 + 12")
    func creature (_ m: Match, _ side: Side, _ name: String) -> Card? { m [side].board.first { $0.name == name } }
    func at (_ m: Match, _ name: String) -> Target { .creature (m.id (.two, name)) }

    do { // Drawing: Hermes, Hind, Golden Apple, Jason
        var m = setup (mine: ["Perseus", "Medea", "Achilles"], hand: ["Hermes", "Ceryneian Hind", "Golden Apple", "Jason"], mana: 20)
        expect (m.cast ("Hermes") && m.one.hand.count == 4, "hermes draws"); expect (m.cast ("Ceryneian Hind") && m.one.hand.count == 4, "hind draws")
        expect (m.cast ("Golden Apple") && m.one.hand.count == 4 && m.one.health == 33, "apple heals and draws")
        expect (m.cast ("Jason") && m.one.hand.count == 5, "jason draws at most 2")
    }
    do { // Artemis, Thanatos, Siren, Chimera
        var m = setup (theirs: ["Medusa", "Zeus"], hand: ["Artemis", "Thanatos", "Siren"], mana: 20)
        expect (!m.cast ("Artemis"), "artemis needs a target")
        expect (m.cast ("Artemis", at: at (m, "Medusa")) && creature (m, .two, "Medusa")?.damage == 3, "artemis hits")
        expect (m.cast ("Siren", at: at (m, "Zeus")) && creature (m, .two, "Zeus")!.isBurdened, "siren sings")
        expect (m.cast ("Thanatos", at: at (m, "Zeus")) && m.names (.two) == ["Medusa"], "thanatos kills")
        var n = setup (hand: ["Thanatos", "Chimera"], mana: 20); expect (n.cast ("Thanatos") && n.cast ("Chimera"), "no target needed on an empty board")
        var c = setup (theirs: ["Cyclops"], hand: ["Chimera"]); expect (c.cast ("Chimera") && c.two.board.isEmpty, "chimera burns")
    }
    do { // Dionysus, Whirlpool, River Alpheus
        var m = setup (mine: ["Harpy"], theirs: ["Cyclops"], hand: ["Dionysus", "River Alpheus"], mana: 20); let deck = m.two.deck.count
        expect (m.cast ("Dionysus") && m.two.board.isEmpty && m.two.deck.count == deck + 1, "dionysus shuffles away")
        m.two.board = [card ("Hydra"), Card.pig (), card ("Nemean Lion")]; let hand = m.two.hand.count
        expect (m.cast ("River Alpheus") && m.names (.two) == ["Nemean Lion"] && m.one.board.isEmpty, "alpheus washes all but the lion")
        expect (m.two.hand.count == hand + 1 && m.one.hand.count == 2, "tokens vanish, cards go home")
        var w = setup (theirs: ["Zeus"], hand: ["Whirlpool"]); w.two.board [0].healthBonus = 3
        expect (w.cast ("Whirlpool", at: at (w, "Zeus")) && w.two.hand.contains { $0.name == "Zeus" && $0.healthBonus == 0 }, "whirlpool returns a fresh card")
    }
    do { // Hera, Hephaestus, Aphrodite, Echidna
        var m = setup (mine: ["Zeus", "Harpy"], theirs: ["Aphrodite"], hand: ["Hera", "Echidna"], mana: 20)
        expect (m.attack (.one, at: 0) == 3 && m.attack (.one, at: 1) == 0, "aphrodite charms, never below 0")
        expect (m.cast ("Hera") && m.one.board [0].currentHealth == 8 && m.one.board [1].currentHealth == 2 && m.one.board [2].currentHealth == 6, "hera blesses other gods")
        expect (m.cast ("Echidna") && m.attack (.one, at: 1) == 1 && m.attack (.one, at: 0) == 3 && m.attack (.one, at: 3) == 2, "echidna helps other monsters")
        var h = setup (mine: ["Hephaestus", "Harpy"]); h.apply (.endTurn); expect (h.one.board [1].currentHealth == 3 && h.one.board [0].currentHealth == 5, "hephaestus forges")
    }
    do { // Arriving ready
        var m = setup (hand: ["Atalanta", "Pegasus", "Jason", "Hippolyta", "Theseus", "Centaur"], mana: 30)
        expect (m.cast ("Atalanta") && m.cast ("Pegasus") && m.cast ("Jason") && m.one.board.map (\.canAttack) == [true, true, false], "atalanta and pegasus charge")
        expect (m.cast ("Hippolyta") && m.cast ("Theseus") && m.cast ("Centaur") && m.one.board.suffix (3).map (\.canAttack) == [false, true, false], "hippolyta leads heroes only")
    }
    do { // Theseus, Hector, Griffin
        var m = setup (mine: ["Theseus", "Griffin", "Cyclops"], theirs: ["Hector", "Minotaur", "Cetus"])
        expect (!m.strike ("Cyclops", "Cetus") && m.strike ("Cyclops", "Hector"), "hector taunts")
        expect (m.strike ("Griffin", "Cetus"), "griffin flies past")
        expect (m.strike ("Theseus", "Minotaur") && creature (m, .two, "Minotaur") == nil, "theseus slays monsters")
        var g = setup (mine: ["Theseus"], theirs: ["Zeus"]); expect (g.strike ("Theseus", "Zeus") && g.two.board [0].damage == 3, "but not gods")
    }
    do { // Orpheus, Persephone
        var m = setup (hand: ["Orpheus"]); m.one.discard = [card ("Harpy"), card ("Zeus")]
        expect (m.cast ("Orpheus", choice: m.one.discard [0].id) && m.one.hand.map (\.name) == ["Harpy"], "orpheus fetches")
        var n = setup (hand: ["Orpheus"]); n.one.discard = [card ("Zeus")]; expect (n.cast ("Orpheus") && n.one.hand.isEmpty, "only small creatures")
        var p = setup (mine: ["Persephone"]); p.one.discard = [card ("Zeus")]; p.apply (.endTurn); p.apply (.endTurn)
        expect (p.one.hand.contains { $0.name == "Zeus" } && p.one.discard.isEmpty, "persephone returns the dead")
    }
    do { // Sphinx, Triton, Nemean Lion
        var m = setup (mine: ["Triton"], theirs: ["Sphinx", "Nemean Lion"], hand: ["Lightning Bolt", "Poseidon's Tide"], mana: 7)
        expect (!m.cast ("Lightning Bolt", at: at (m, "Nemean Lion")), "the lion can't be targeted")
        expect (m.cast ("Lightning Bolt", at: .hero) && m.two.health == 26 && m.one.mana == 4, "sphinx taxes, triton adds 1")
        expect (m.cast ("Poseidon's Tide") && m.two.board.map (\.damage) == [3, 0], "tide misses the lion")
        var l = setup (theirs: ["Nemean Lion"], hand: ["Poseidon's Tide", "Curse of Circe"]); expect (!l.cast ("Poseidon's Tide") && !l.cast ("Curse of Circe", at: at (l, "Nemean Lion")), "nothing to hit")
    }
    do { // Deaths: Shade, Charon, Fury, Styx, Geryon
        var m = setup (mine: ["Shade", "Charon", "Fury"], theirs: ["Cetus"], hand: ["River Styx"])
        expect (m.cast ("River Styx", at: .creature (m.id (.one, "Charon"))), "styx")
        let hand = m.one.hand.count
        expect (m.strike ("Shade", "Cetus") && m.one.hand.count == hand + 1 && m.one.health == 31 && m.attack (.one, at: 1) == 4, "shade draws, charon heals, fury grows")
        expect (m.strike ("Charon", "Cetus") && creature (m, .one, "Charon")?.currentHealth == 1 && !creature (m, .one, "Charon")!.isDipped, "styx saves once")
        var g = setup (mine: ["Geryon"], theirs: ["Medusa"])
        expect (g.strike ("Geryon", "Medusa") && g.one.board.map (\.currentHealth) == [3] && g.one.discard.count == 1, "second body")
        for size in [3, 2] { g.two.board = [card ("Medusa")]; g.one.board [0].canAttack = true; expect (g.one.board [0].attack == size && g.strike ("Geryon", "Medusa"), "body \(size)") }
        expect (g.one.board.isEmpty && g.one.discard.count == 1, "three bodies, one card")
    }
    do { // Scylla, Charybdis, Bull, Mares
        var m = setup (mine: ["Scylla", "Charybdis"], theirs: ["Minotaur", "Centaur"])
        expect (m.strike ("Scylla", "Minotaur") && m.two.board.map (\.damage) == [3, 1], "scylla splashes")
        m.apply (.endTurn); expect (m.names (.two) == ["Centaur"] && m.two.board [0].damage == 0, "charybdis finishes the wounded, others heal")
        var b = setup (mine: ["Cretan Bull"]); b.apply (.endTurn); b.apply (.endTurn); expect (b.attack (.one, at: 0) == 4, "the bull grows")
        var h = setup (mine: ["Mares of Diomedes"], theirs: ["Cyclops"]); expect (h.strike ("Mares of Diomedes", "Cyclops") && h.one.health == 32, "mares feed")
    }
    do { // Tokens and plain bodies
        var m = setup (hand: ["Stymphalian Birds", "Hydra's Lair", "Ajax", "Cetus", "Erymanthian Boar"], mana: 30)
        expect (m.cast ("Stymphalian Birds") && m.cast ("Hydra's Lair") && m.one.board.filter (\.isToken).count == 3 && m.one.board.count == 4, "birds and heads")
        expect (m.cast ("Ajax") && m.cast ("Cetus") && m.cast ("Erymanthian Boar") && m.one.board.count == 7, "bodies")
    }
    do { // Leash
        var m = setup (theirs: ["Medusa", "Zeus"], hand: ["Heracles's Leash", "River Alpheus"], mana: 20)
        expect (!m.cast ("Heracles's Leash", at: at (m, "Zeus")) && m.cast ("Heracles's Leash", at: at (m, "Medusa")) && m.names (.one) == ["Medusa"] && !m.one.board [0].canAttack, "leash takes the weak")
        var n = m; n.one.board [0].canAttack = true; n.two.board = [card ("Cetus"), card ("Medusa")]
        expect (n.strike ("Medusa", "Medusa") && n.two.discard.contains { $0.name == "Medusa" && $0.owner == nil } && !n.one.discard.contains { $0.name == "Medusa" }, "stolen creatures die to their owner")
        expect (m.cast ("River Alpheus") && m.two.hand.contains { $0.name == "Medusa" }, "or go home")
    }
}

/// Random play: nothing may crash, duplicate, vanish, or offer an illegal move.
func testInvariants () {
    for round in 0..<800 {
        // Half with starter decks, half with 28 of all 70 cards.
        func deck () -> [Card] { Card.newDeck (round % 2 == 0 ? Card.starterCards : Array (Card.allCards.shuffled ().prefix (28))) }
        var m = Match (first: Bool.random () ? .one : .two, decks: (deck (), deck ()))
        func owned () -> [Side: [String]] {
            var cards: [Side: [String]] = [.one: [], .two: []]
            for s in [Side.one, .two] { for c in m [s].hand + m [s].board + m [s].deck + m [s].discard where !c.isToken { cards [c.owner ?? s]!.append (c.name) } }
            return cards.mapValues { $0.sorted () }
        }
        let dealt = owned ()
        for _ in 0..<600 where m.winner == nil {
            let action = m.legalActions ().randomElement ()!
            expect (m.apply (action), "legal action applies: \(action)")
            for s in [Side.one, .two] {
                let p = m [s], all = p.hand + p.board + p.deck + p.discard
                expect (Set (all.map (\.id)).count == all.count, "no card exists twice")
                expect (!(p.hand + p.deck + p.discard).contains { $0 != $0.fresh () }, "cards off the board are reset")
                expect (!(p.hand + p.deck + p.discard).contains (where: \.isToken), "tokens only on the board")
                expect (p.mana >= 0 && p.board.count <= 7 && p.hand.count <= 10 && p.board.allSatisfy { $0.currentHealth > 0 }, "limits hold")
            }
            expect (owned () == dealt, "each player always owns the same 28 cards")
        }
        let back = try! JSONDecoder ().decode (Match.self, from: JSONEncoder ().encode (m))
        expect (back == m, "match survives encoding")
    }
}

/// Following the guide always wins, whatever the shuffle.
func testGuide () {
    for _ in 0..<200 {
        var m = Guide.newMatch ()
        for (i, step) in Guide.steps.enumerated () {
            for _ in 0..<5 where m.active == .two { m.apply (Guide.opponentAction (in: m)) }
            func on (_ name: String?) -> Target { name.map { n in .creature (m.two.board.first { $0.name == n }?.id ?? "") } ?? .hero }
            let action: GameAction
            switch step.goal {
            case .play (let name, let target):
                action = .play (cardID: m.one.hand.first { $0.name == name }?.id ?? "", target: target == nil ? nil : on (target))
            case .attack (let name, let target):
                action = .attack (attackerID: m.one.board.first { $0.name == name }?.id ?? "", target: on (target))
            case .endTurn: action = .endTurn
            }
            expect (m.winner == nil && m.active == .one && m.apply (action), "guide step \(i + 1) works")
        }
        expect (m.winner == .one, "the guide ends in victory")
    }
}

// MARK: Progress

func testProgress () {
    do { // The numbers promised in PLAN-4.0.md
        expect (XP.total (for: 2) == 88 && XP.total (for: 40) == 9360, "level sizes")
        expect ((1...40).allSatisfy { XP.level (for: XP.total (for: $0)) == $0 } && XP.level (for: 87) == 1 && XP.level (for: 99_999) == 40, "levels")
        expect (XP.reward (won: true, against: .online, turns: 3, forfeited: true) == 0 && XP.reward (won: true, against: .online, turns: 4, forfeited: true) == 100, "early quits give nothing")
        expect (XP.reward (won: false, against: .god, turns: 9, forfeited: true) == 0 && XP.reward (won: false, against: .god, turns: 9, forfeited: false) == 25, "quitting gives nothing")
        let rewards = (2...40).compactMap (Reward.at), cards = rewards.compactMap { if case .card (let n) = $0 { return n }; return nil }
        expect (rewards.count == 39 && Set (cards) == Set (Card.levelCards.map (\.name)) && cards.count == 30, "every level card is given once")
        expect (rewards.allSatisfy { if case .look (let id) = $0 { return Look.named (id) != nil }; return true }, "looks exist")
        expect (Set (Look.all.map (\.id)).count == Look.all.count, "look ids differ")
    }
    do { // Levels, titles, laurels
        var p = Profile (); expect (p.level == 1 && p.title == "Mortal" && p.ownedCards.count == 28 && p.boosters == 0, "a new player")
        p.add (XP.total (for: 40), to: .xp, device: "a"); expect (p.level == 40 && p.ownedCards.count == 58 && p.title == "Titan" && p.laurels == 0 && p.boosters == 8, "level 40")
        p.add (1100, to: .xp, device: "a"); expect (p.laurels == 2 && p.step == (100, 500), "laurels")
        expect (Look.all.allSatisfy { p.owns ($0) || $0.stars > 0 || $0.product != nil }, "all level looks")
    }
    do { // Boosters
        var p = Profile (); p.add (XP.total (for: 10), to: .xp, device: "a")
        expect (p.boosters == 2 && p.useBooster (device: "a") && p.boosters == 1 && !p.useBooster (device: "a"), "one at a time")
        expect (p.finish (won: false, xp: 25, device: "a") == 25 && p.boostedWinsLeft == 5, "losses don't use it up")
        expect (p.finish (won: true, xp: 0, device: "a") == 0 && p.boostedWinsLeft == 5, "nor do wins without XP")
        for _ in 0..<5 { expect (p.finish (won: true, xp: 40, device: "a") == 80, "double") }
        expect (p.finish (won: true, xp: 40, device: "a") == 40 && p.boostedWinsLeft == 0 && p [.wins] == 7, "then back to normal")
    }
    do { // Two devices
        var a = Profile (); a.add (100, to: .xp, device: "a"); a.save (Deck (id: 1, name: "Old", cards: [], edited: Date (timeIntervalSince1970: 1)))
        var b = a; a.add (40, to: .xp, device: "a"); b.add (60, to: .xp, device: "b"); b.save (Deck (id: 1, name: "New", cards: [], edited: Date (timeIntervalSince1970: 2))); b.reach (streak: 4)
        let m = a.merged (with: b)
        expect (m.xp == 200 && m == b.merged (with: a) && m == m.merged (with: a) && m.decks.map (\.name) == ["New"] && m.bestStreak == 4, "nothing lost, order doesn't matter")
        expect (try! JSONDecoder ().decode (Profile.self, from: JSONEncoder ().encode (m)) == m, "saves and loads")
    }
    do { // Decks
        let starter = Set (Deck.starter.cards), all = Set (Card.allCards.map (\.name))
        expect (Deck.starter.problem (owned: starter) == nil, "the starter deck is legal")
        var d = Deck.starter; d.cards [0] = "Hera"; expect (d.problem (owned: starter) != nil && d.problem (owned: all) == nil, "must own the cards")
        d.cards [10] = "Hermes"; expect (d.problem (owned: all) == "At most 6 gods.", "gods are limited")
        d.cards.removeLast (); d.cards [10] = "Ajax"; expect (d.problem (owned: all) == "Add 1 more.", "28 cards")
        expect (Deck.deal (["Zeus"]).count == 28 && Set (Deck.deal (Array (repeating: "Zeus", count: 28)).map (\.name)) == starter, "bad decks become the starter deck")
        for _ in 0..<300 {
            var f = Deck (id: 1, name: "", cards: Array (all.filter { Card.named ($0)!.type != .god }.shuffled ().prefix (Int.random (in: 0...20)))); let kept = f.cards
            f.fill (from: all); expect (f.problem (owned: all) == nil && Array (f.cards.prefix (kept.count)) == kept, "auto-fill keeps your cards and is legal")
            var s = Deck (id: 1, name: "", cards: []); s.fill (from: starter); expect (s.problem (owned: starter) == nil, "auto-fill works for a new player")
            for level in [1, 12, 40] { for x in Difficulty.allCases { expect (Deck (id: 0, name: "", cards: Deck.opponent (x, playerLevel: level)).problem (owned: all) == nil, "opponents have legal decks") } }
        }
    }
}

// MARK: Labours

/// Plays every Labour to the end, then checks each twist on its own.
func testLabours () {
    func start (_ n: Int, mana: Int = 10) -> Match { var m = Match (labour: Labour.all [n - 1], deck: Card.newDeck ()); m.one.maxMana = mana; m.one.mana = mana; return m }
    func card (_ name: String, ready: Bool = false) -> Card { var c = Card.newDeck ([Card.named (name)!]) [0]; c.canAttack = ready; return c }
    func play (_ m: inout Match, _ name: String, on target: Target? = nil) -> Bool { let c = card (name); m.one.hand = [c]; return m.apply (.play (cardID: c.id, target: target)) }
    expect (Labour.all.map (\.id) == Array (1...12) && Labour.all.map (\.card) == Card.labourCards, "twelve, in order")
    for labour in Labour.all {
        for _ in 0..<12 {
            var m = Match (labour: labour, deck: Card.newDeck ()), steps = 0
            expect (m.two.health == labour.health && m.active == .one && m.two.hand.count == labour.hand, "set up")
            expect (labour.cards.allSatisfy { n in Card.named (n) != nil }, "\(labour.name)'s cards exist")
            while m.winner == nil && steps < 900 { expect (m.apply (Int.random (in: 0..<12) > 0 ? AIPlayer.nextAction (in: m, difficulty: .mortal) : .endTurn), "legal"); steps += 1
                expect (m.one.board.count <= 7 && m.two.board.count <= 7 && m.one.hand.count <= 10 && m.one.mana >= 0, "limits hold") }
            expect (m.winner != nil, "\(labour.name) ends")
            expect ((labour.stars (in: m) & 1 == 1) == (m.winner == .one), "a star for winning")
        }
    }
    do { // 1: the lion only guards
        var m = start (1); let lion = m.two.board [0]; m.one.board = [card ("Zeus", ready: true)]; m.two.board.append (card ("Harpy"))
        expect (m.attackTargets (for: m.one.board [0].id, side: .one) == [.creature (lion.id)], "guards")
        expect (!play (&m, "Curse of Circe", on: .creature (lion.id)), "no spells")
        for _ in 1...3 { m.apply (.endTurn); expect (m.active == .one || !m.two.board.contains { $0.isToken && $0.canAttack }, "never attacks") }
    }
    do { var m = start (2); m.apply (.endTurn); expect (m.two.has ("Hydra Head"), "2: a head"); m.apply (.endTurn); m.apply (.endTurn); expect (m.two.board.filter { $0.name == "Hydra Head" }.count == 2, "one each turn") }
    do { var m = start (3); while m.winner == nil { m.apply (.endTurn); m.one.board = []; m.two.board = [] }; expect (m.winner == .two && m.one.turnsTaken == 10 && m.one.health > 0, "3: escapes after turn 10") }
    do { // 4: snow
        var m = start (4); m.two.hand = []; expect (play (&m, "Cyclops"), "played"); m.apply (.endTurn); m.apply (.endTurn); expect (!m.one.board [0].canAttack, "4: still resting")
        m.apply (.endTurn); m.apply (.endTurn); expect (m.one.board [0].canAttack, "then ready")
        m = start (4); expect (play (&m, "Perseus") && !m.one.board [0].canAttack, "no charging"); m.apply (.endTurn); m.apply (.endTurn); expect (m.one.board [0].canAttack, "but ready next turn")
    }
    do { // 5: filth
        var m = start (5); let filth = m.one.hand.filter { $0.name == "Filth" }; expect (filth.count == 3, "5: three")
        for f in filth { expect (m.apply (.play (cardID: f.id)), "cleared") }
        expect (m.one.mana == 7 && m.one.discard.isEmpty && !m.one.hand.contains { $0.name == "Filth" }, "for good"); m.winner = .one; expect (Labour.all [4].stars (in: m) == 7, "all stars")
    }
    do { var m = start (6); expect (m.two.board.count == 3, "6: birds"); m.apply (.endTurn); expect (!m.two.board.contains (where: \.canAttack), "asleep at first"); m.apply (.endTurn)
        m.one.mana = 5; expect (play (&m, "Poseidon's Tide"), "tide"); m.winner = .one; expect (Labour.all [5].stars (in: m) & 4 == 4, "the birds' star") }
    do { var m = start (7); m.apply (.endTurn); expect (m.two.board [0].attackBonus == 1, "7: grows") }
    do { // 8: losses heal the enemy
        var m = start (8); m.one.board = [card ("Harpy", ready: true)]; m.two.board = [card ("Cetus")]; let h = m.two.health
        m.apply (.attack (attackerID: m.one.board [0].id, target: .creature (m.two.board [0].id))); expect (m.two.health == h + 2 && m.tally ["lost"] == 1, "8: heals 2")
    }
    do { var m = start (9); m.apply (.endTurn); m.two.mana = 10; let c = card ("Cyclops"); m.two.hand = [c]; expect (m.apply (.play (cardID: c.id)) && m.two.board.last!.canAttack, "9: charges")
        m = start (9); expect (play (&m, "Cyclops") && !m.one.board [0].canAttack, "but ours don't") }
    do { // 10: three bodies
        var m = start (10)
        for body in 1...3 { expect (m.winner == nil && m.two.health == 12, "body \(body)"); m.two.board = []; m.one.board = [card ("Cetus", ready: true), card ("Cetus", ready: true)]
            for c in m.one.board where m.winner == nil && m.labourCount == body - 1 { m.apply (.attack (attackerID: c.id, target: .hero)) } }
        expect (m.winner == .one, "10: then he falls")
    }
    do { var m = Match (labour: Labour.all [10], deck: Card.newDeck ()); expect (m.one.mana == 0 && m.events.last?.amount == 0, "11: heavy"); m.apply (.endTurn); m.apply (.endTurn); expect (m.one.mana == 1, "every turn")
        while m.winner == nil { m.apply (.endTurn); m.one.board = []; m.two.board = [] }; expect (m.winner == .one && m.two.turnsTaken == 8, "held for 8 turns") }
    do { // 12: three returns
        var m = start (12); m.two.board = [card ("Harpy"), card ("Harpy"), card ("Harpy"), card ("Harpy")]; expect (play (&m, "Poseidon's Tide"), "tide")
        expect (m.two.board.count == 3 && m.labourCount == 3 && m.two.discard.count == 1, "12: three come back"); m.one.mana = 9; expect (play (&m, "Poseidon's Tide") && m.two.board.isEmpty, "once")
    }
    do { // Prizes
        var p = Profile (); expect (p.isOpen (Labour.all [0]) && !p.isOpen (Labour.all [1]), "in order")
        expect (p.win (Labour.all [0], stars: 3) == [.card ("Nemean Lion")] && p.win (Labour.all [0], stars: 5).isEmpty && p.stars == 3 && p.isOpen (Labour.all [1]) && p.ownedCards.contains ("Nemean Lion"), "stars add up")
        for l in Labour.all [1...2] { _ = p.win (l, stars: 7) }
        expect (p.win (Labour.all [3], stars: 7) == [.card ("Erymanthian Boar"), .look ("back_nemea")], "a look at 12 stars")
        for l in Labour.all { _ = p.win (l, stars: 7) }; expect (p.stars == 36 && p.ownedCards.count == 40 && p.owns (Look.named ("board_garden")!), "all of them")
    }
}

// MARK: Player

final class FakeCloud: CloudStore {
    var saved: [String: Any] = [:]
    func data (forKey key: String) -> Data? { saved [key] as? Data }
    func set (_ value: Any?, forKey key: String) { saved [key] = value }
    func synchronize () -> Bool { true }
}

func testPlayer () {
    func storage () -> UserDefaults { let name = "olympus.test.\(UUID ().uuidString)"; let d = UserDefaults (suiteName: name)!; d.removePersistentDomain (forName: name); suites.append (name); return d }
    var suites: [String] = []; defer { suites.forEach { UserDefaults ().removePersistentDomain (forName: $0) } }
    let cloud = FakeCloud (), phone = storage (), tablet = storage ()
    phone.set (100, forKey: "stats.wins"); phone.set (7, forKey: "stats.losses"); phone.set (3, forKey: "stats.streak"); phone.set (9, forKey: "stats.bestStreak")
    var a = Player (defaults: phone, cloud: cloud)
    expect (a.profile.level == 10 && a.played == 107 && a.streak == 3 && a.profile.bestStreak == 9, "the old record comes along")
    a = Player (defaults: phone, cloud: cloud); expect (a.profile.xp == 1080 && a.played == 107, "only once")
    let b = Player (defaults: tablet, cloud: cloud); expect (b.profile.level == 10 && b.streak == 0, "a new device catches up")
    let gain = b.finish (Outcome (won: true, xp: 90)); expect (gain == Gain (xp: 90, from: 10, to: 10, laurels: 0, achievements: []), "a win")
    expect (b.finish (Outcome (won: true, xp: 90)).rewards == [Reward.at (11)!], "a level")
    _ = a.finish (Outcome (won: false, xp: 25)); expect (a.profile.xp == 1285 && a.streak == 0, "both devices count")
    expect (Player (defaults: tablet, cloud: cloud).profile == a.profile, "and agree")

    var deck = a.newDeck ()!; expect (deck.id == 1 && a.deck == .starter && a.decks.count == 1, "a new deck isn't used until chosen")
    a.choose (deck); expect (a.deck.id == 1, "chosen"); deck.cards.removeLast (); a.save (deck); expect (a.deck == .starter, "unfinished decks aren't played")
    a.delete (deck); expect (a.decks.isEmpty && Player (defaults: tablet, cloud: cloud).decks.isEmpty, "deleted everywhere")
    for _ in 1...5 { expect (a.newDeck () != nil, "five slots") }; expect (a.newDeck () == nil, "only five")
    a.choose (Look.named ("board_summit")!); expect (a.look (.board).id == "board_bg", "looks must be earned")
    a.choose (Look.named ("back_laurel")!); expect (Player (defaults: phone, cloud: nil).look (.back).id == "back_laurel", "and are remembered")

    cloud.saved ["profile"] = Data ("newer".utf8); _ = a.finish (Outcome (won: true, xp: 40))
    expect (cloud.data (forKey: "profile") == Data ("newer".utf8), "unreadable data is left alone")
    expect ((try? JSONDecoder ().decode (Profile.self, from: Data ("{}".utf8))) == Profile (), "missing parts are fine")
}

// MARK: Leagues, achievements, shop

func testLeagues () {
    do { // Points
        var p = Profile (); expect (p.league == .bronze && p.rank (won: false, against: .gold, device: "a") == 0 && p.leaguePoints == 0, "never below zero")
        expect (p.rank (won: true, against: .bronze, device: "a") == 30 && p.rank (won: true, against: .silver, device: "a") == 40 && p.rank (won: false, against: .bronze, device: "a") == -15 && p.leaguePoints == 55, "points")
        for _ in 0..<2 { _ = p.rank (won: true, against: .bronze, device: "a") }; expect (p.league == .silver && p.leaguePoints == 115, "silver")
        expect (p.rank (won: false, against: .bronze, device: "a") == -15 && p.rank (won: false, against: .bronze, device: "a") == 0 && p.league == .silver, "never leaves a league")
        expect (p.rank (won: true, against: .bronze, device: "a") == 20 && p.leaguePoints == 120, "wins count at once")
        var q = p; for _ in 0..<5 { _ = p.rank (won: false, against: .bronze, device: "a"); _ = q.rank (won: false, against: .bronze, device: "b") }
        expect (p.merged (with: q).leaguePoints == 100 && p.merged (with: q) == q.merged (with: p), "even across devices")
        // Someone who wins half their matches gets there, in about the promised time.
        var total = 0; for _ in 0..<400 { var r = Profile (), n = 0; while r.league != .olympian && n < 5000 { _ = r.rank (won: Bool.random (), against: r.league, device: "a"); n += 1 }; total += n }
        expect ((90...170).contains (total / 400), "an even player needs about 130 matches: \(total / 400)")
    }
    do { // Achievements
        expect (Achievement.all.count == 17 && Achievement.all.reduce (0) { $0 + $1.points } == 1000 && Set (Achievement.all.map (\.id)).count == 17, "17 worth 1,000")
        expect (Achievement.all.allSatisfy { !$0.isDone (Profile ()) }, "nobody starts with one")
        let p = Player (defaults: nil, cloud: nil); p.finishGuide ()
        expect (p.finish (Outcome (won: true, xp: 90, opponent: .god, hasPig: true)).achievements.map (\.id) == ["first_win", "beat_god", "pig"], "earned in a match")
        expect (p.finish (Outcome (won: true, xp: 90, opponent: .god, hasPig: true)).achievements.isEmpty, "only once")
        var d = p.newDeck ()!; p.choose (d); expect (p.finish (Outcome (won: true, xp: 40)).achievements.isEmpty, "a copy of the starter deck doesn't count")
        d.cards.removeAll { $0 == "Harpy" }; d.cards.append ("Centaur"); p.save (d); expect (p.deck.id == 1 && p.finish (Outcome (won: true, xp: 40)).achievements.map (\.id) == ["own_deck"], "a changed one does")
        let g = p.finish (Outcome (won: true, xp: 100, opponent: .online, rival: .gold)); expect (g.points == 40 && g.league == nil && g.achievements.map (\.id) == ["streak_5", "online_win"], "online")
        for _ in 0..<40 { _ = p.finish (Outcome (won: true, xp: 0, opponent: .online, rival: .olympian)) }; expect (Achievement.all.first { $0.id == "olympian" }!.isDone (p.profile), "olympian")
    }
    do { // Closing the app during a match that counts
        let name = "olympus.test.\(UUID ().uuidString)", d = UserDefaults (suiteName: name)!; d.removePersistentDomain (forName: name); defer { d.removePersistentDomain (forName: name) }
        let p = Player (defaults: d, cloud: nil); for _ in 0..<2 { _ = p.finish (Outcome (won: true, xp: 0, opponent: .online, rival: .bronze)) }
        p.startRanked (); let q = Player (defaults: d, cloud: nil); expect (q.profile.leaguePoints == 45 && q.streak == 0 && q.profile [.losses] == 1, "is a loss")
        expect (Player (defaults: d, cloud: nil).profile.leaguePoints == 45, "once")
    }
    do { // Shop
        expect (Shop.offers (bought: [], level: 1) == Shop.all, "everything")
        expect (!Shop.offers (bought: [], level: 40).contains (Shop.boosters), "no boosters at level 40")
        expect (Shop.offers (bought: [Shop.blessing], level: 5) == Shop.looks, "nothing that would do nothing")
        expect (Shop.offers (bought: [Shop.sea], level: 5) == [Shop.boosters, Shop.blessing, Shop.underworld, Shop.golden], "no paying twice")
        expect (Shop.offers (bought: [Shop.patron], level: 5).isEmpty, "the patron has it all")
        let p = Player (defaults: nil, cloud: nil), look = Look.named ("board_sea")!; p.choose (look); expect (p.look (.board).id == "board_bg", "not yet bought")
        p.setPurchases ([Shop.patron]); p.choose (look); expect (p.look (.board) == look && p.hasBlessing, "bought"); p.setPurchases ([]); expect (p.look (.board).id == "board_bg", "refunded")
        p.addBoosters (order: "1"); p.addBoosters (order: "1"); expect (p.profile.boosters == 3, "an order counts once"); p.useBooster ()
        expect (p.finish (Outcome (won: true, xp: 40)).xp == 80, "a booster doubles"); p.setPurchases ([Shop.blessing])
        expect (p.finish (Outcome (won: true, xp: 40)).xp == 120 && p.finish (Outcome (won: false, xp: 25)).xp == 50, "with the Blessing it triples")
        expect (p.finish (Outcome (won: true, xp: 125, labour: Labour.all [0], stars: 1, isPrize: true)).xp == 125 && p.profile.boostedWinsLeft == 3, "a Labour's prize is never multiplied")
    }
}

// MARK: AI

func play (_ a: Difficulty, _ b: Difficulty, first: Side) -> (winner: Side?, turns: Int) {
    var m = Match (first: first)
    for _ in 0..<1500 where m.winner == nil {
        let ok = m.apply (AIPlayer.nextAction (in: m, difficulty: m.active == .one ? a : b))
        if !ok { expect (false, "AI made an illegal move"); break }
    }
    return (m.winner, max (m.one.turnsTaken, m.two.turnsTaken))
}

func series (_ a: Difficulty, _ b: Difficulty, games: Int) -> Double {
    let lock = NSLock (); var wins = 0, done = 0, firstWins = 0, turns = 0
    DispatchQueue.concurrentPerform (iterations: games) { i in
        let first: Side = i % 2 == 0 ? .one : .two
        let r = play (a, b, first: first)
        lock.lock (); done += r.winner == nil ? 0 : 1; wins += r.winner == .one ? 1 : 0
        firstWins += r.winner == first ? 1 : 0; turns += r.turns; lock.unlock ()
    }
    print ("  \(a) vs \(b): \(wins)/\(games) won, \(done) finished, first player won \(firstWins), \(turns / games) turns on average")
    return Double (wins) / Double (games)
}

func testAI () {
    do { // Doesn't waste cards
        let m = setup (hand: ["Olympian Blessing", "Lightning Bolt", "Shield of Sparta"])
        expect (AIPlayer.nextAction (in: m, difficulty: .god) == .endTurn, "holds spells with no use")
        var l = setup (mine: ["Cyclops", "Cyclops"], theirs: ["Harpy"]); l.two.health = 3
        for _ in 0..<2 { l.apply (AIPlayer.nextAction (in: l, difficulty: .god)) }
        expect (l.winner == .one, "clears the blocker, then takes lethal")
    }
    let heroRate = series (.hero, .mortal, games: 200)
    // The God wins about 68%. With only 100 games, bad luck alone sometimes missed the mark.
    let godRate = series (.god, .hero, games: 400)
    _ = series (.god, .god, games: 100)
    expect (heroRate > 0.6, "Hero beats Mortal"); expect (godRate > 0.55, "God beats Hero")
    let m = setup (mine: ["Zeus", "Harpy", "Cyclops", "Hydra"], theirs: ["Hades", "Harpy", "Cyclops", "Ares"], hand: ["Lightning Bolt", "Harpy", "Medea", "Prometheus's Fire", "Athena"])
    let t = Date (); _ = AIPlayer.nextAction (in: m, difficulty: .god)
    print (String (format: "  God's decision on a busy board: %.0f ms", Date ().timeIntervalSince (t) * 1000))
}

// MARK: Online

/// A pretend Game Center: pairs whoever searches in the same group. Delivery is async.
@MainActor final class Center {
    var waiting: [(link: Link, group: Int)] = []
    /// Drops this many messages, to imitate a bad start.
    var lose = 0
    func join (_ link: Link, _ group: Int) {
        if let i = waiting.firstIndex (where: { $0.group == group }) {
            let other = waiting.remove (at: i).link
            link.peer = other; other.peer = link
            link.later { link.onConnected? () }; other.later { other.onConnected? () }
        } else { waiting.append ((link, group)) }
    }
}
@MainActor final class Link: MatchLink {
    let center: Center; weak var peer: Link?
    var onConnected: (() -> Void)?, onDisconnected: (() -> Void)?, onData: ((Data) -> Void)?, onFailed: ((String) -> Void)?
    var opponentName: String? = "Rival", isOnline = true, isCut = false, isClosed = false
    static var biggest = 0
    init (_ c: Center) { center = c }
    func later (_ f: @escaping @MainActor () -> Void) { Task { @MainActor in try? await Task.sleep (for: .milliseconds (3)); if !self.isClosed { f () } } }
    func search (group: Int) { later { self.center.join (self, group) } }
    func send (_ data: Data) {
        Link.biggest = max (Link.biggest, data.count)
        if center.lose > 0 { center.lose -= 1; return }
        guard !isCut, !isClosed, let peer else { return }
        peer.later { peer.onData? (data) }
    }
    func close () {
        isClosed = true
        center.waiting.removeAll { $0.link === self }
        if let peer, !peer.isClosed { peer.later { peer.onDisconnected? () } }
    }
    /// The connection drops, or comes back, for both players.
    func cut () { for l in [self, peer!] { l.isCut = true; l.later { l.onDisconnected? () } } }
    func mend () { for l in [self, peer!] { l.isCut = false; l.later { l.onConnected? () } } }
}
/// A device, which remembers its current link so tests can break it.
@MainActor final class Device {
    var link: Link!, manager: MultiplayerManager!
    init (_ c: Center, _ t: MultiplayerManager.Timing) { manager = MultiplayerManager (timing: t) { [unowned self] in self.link = Link (c); return self.link } }
}

@MainActor func until (_ what: String, _ ok: () -> Bool) async {
    for _ in 0..<300 { if ok () { break }; try? await Task.sleep (for: .milliseconds (10)) }
    expect (ok (), what)
}

@MainActor func testOnline () async {
    let quick = MultiplayerManager.Timing (hello: 0.05, handshake: 0.3, join: 0.4, turn: 30, grace: 1, reconnect: 0.25, close: 0.05)
    func matched (_ c: Center, _ t: MultiplayerManager.Timing? = nil) async -> (Device, Device) {
        let a = Device (c, t ?? quick), b = Device (c, t ?? quick)
        a.manager.findMatch (); b.manager.findMatch ()
        await until ("searchers meet") { a.manager.state == .matched && b.manager.state == .matched }
        return (a, b)
    }
    do { // A whole game in step
        let (x, y) = await matched (Center ()), a = x.manager!, b = y.manager!
        expect (a.mySide != b.mySide && a.latest == b.latest, "same match, opposite sides")
        expect (a.opponentName == "Rival", "knows the opponent's name")
        for _ in 0..<1500 {
            guard let m = a.latest, m.winner == nil else { break }
            let actor = a.mySide == m.active ? a : b, other = actor === a ? b : a
            var next = m; next.apply (AIPlayer.nextAction (in: m, difficulty: .mortal)); actor.send (next)
            for _ in 0..<400 where other.latest != next { try? await Task.sleep (for: .milliseconds (1)) }
            if other.latest != next { expect (false, "clients in sync"); break }
        }
        expect (a.latest?.winner != nil && a.latest == b.latest, "both see the same winner")
        let winner = a.latest?.winner
        a.leave (); try? await Task.sleep (for: .milliseconds (400))
        expect (b.latest?.winner == winner && b.reconnectDeadline == nil, "leaving a finished game changes nothing")
        expect (Link.biggest < 40_000, "messages fit Game Center's 87 KB limit")
        print ("  biggest message: \(Link.biggest) bytes")
    }
    do { // Lost messages at the start
        let c = Center (); c.lose = 3
        let (a, b) = await matched (c)
        await until ("deal survives lost messages") { a.manager.latest == b.manager.latest }
    }
    do { // An opponent who connects but never answers
        let c = Center (), ghost = Link (c); ghost.search (group: MultiplayerManager.group (for: nil))
        try? await Task.sleep (for: .milliseconds (30))
        let a = Device (c, quick), b = Device (c, quick)
        a.manager.findMatch (); try? await Task.sleep (for: .milliseconds (100)); b.manager.findMatch ()
        await until ("players get past a silent opponent") { a.manager.state == .matched && b.manager.state == .matched }
    }
    do { // Three players
        let c = Center (), d = [Device (c, quick), Device (c, quick), Device (c, quick)]
        d.forEach { $0.manager.findMatch () }
        await until ("two of three meet") { d.filter { $0.manager.state == .matched }.count == 2 }
        try? await Task.sleep (for: .milliseconds (400))
        let left = d.first { $0.manager.state == .searching }
        expect (left != nil, "third player keeps waiting")
        left?.manager.cancelSearch (); expect (left?.manager.state == .idle, "search can be cancelled")
        try? await Task.sleep (for: .milliseconds (20)); expect (c.waiting.isEmpty, "cancelling leaves nothing behind")
    }
    do { // Private codes
        let c = Center (), a = Device (c, quick), b = Device (c, quick), stranger = Device (c, quick)
        a.manager.hostPrivate ()
        guard case .hosting (let code) = a.manager.state else { expect (false, "has a code"); return }
        stranger.manager.findMatch (); try? await Task.sleep (for: .milliseconds (60))
        expect (stranger.manager.state == .searching, "public search never meets a private one")
        a.manager.didEnterBackground (); a.manager.willEnterForeground ()
        expect (a.manager.state == .hosting (code: code), "code survives leaving the app to send it")
        b.manager.joinPrivate (code: " \(code.lowercased ()) ")
        await until ("friends connect by code") { a.manager.state == .matched && b.manager.state == .matched }
        let d = Device (c, quick); d.manager.joinPrivate (code: "ZZZZZ")
        await until ("wrong code explains itself") { if case .failed = d.manager.state { return true }; return false }
        d.manager.joinPrivate (code: "AB"); expect ({ if case .failed = d.manager.state { return true }; return false } (), "short code is refused")
        let codes = (0..<20_000).map { MultiplayerManager.group (for: "K\($0)") }
        expect (Set (codes).count == codes.count && codes.allSatisfy { $0 >= 1_000 && $0 < 2_147_483_647 }, "codes get their own groups")
        expect (MultiplayerManager.group (for: "ABCDE") == 1857431001, "groups are the same on every device")
    }
    do { // Everyone brings their own deck, and a cheat gets the starter deck
        let c = Center (); var mine = Deck (id: 1, name: "", cards: []); mine.fill (from: Set (Card.allCards.map (\.name)))
        let links = (Link (c), Link (c)), cheat = Array (repeating: "Zeus", count: 28)
        let a = MultiplayerManager (deck: mine.cards, league: .gold, timing: quick) { links.0 }, b = MultiplayerManager (deck: cheat, timing: quick) { links.1 }
        a.findMatch (); b.findMatch (); await until ("matched") { a.state == .matched && b.state == .matched }
        func names (_ m: MultiplayerManager) -> [String] { let p = a.latest! [m.mySide]; return (p.hand + p.deck).map (\.name).sorted () }
        expect (names (a) == mine.cards.sorted () && names (b) == Deck.starter.cards.sorted (), "own decks online")
        expect (a.isRanked && a.opponentLeague == .bronze && b.opponentLeague == .gold, "leagues are exchanged")
        a.leave (); b.leave ()
    }
    do { // Quit
        let (a, b) = await matched (Center ())
        b.manager.leave ()
        await until ("quitting forfeits") { a.manager.latest?.winner == a.manager.mySide }
        expect (b.manager.state == .idle, "quitter is back in the lobby")
    }
    do { // A short interruption, with a move made during it
        let (a, b) = await matched (Center ())
        a.link.cut ()
        await until ("both notice the drop") { a.manager.reconnectDeadline != nil && b.manager.reconnectDeadline != nil }
        let actor = a.manager.latest!.active == a.manager.mySide ? a : b, other = actor === a ? b : a
        var next = actor.manager.latest!; next.apply (.endTurn); actor.manager.send (next)
        expect (other.manager.latest != next, "move can't arrive yet")
        a.link.mend ()
        await until ("move arrives after reconnecting") { other.manager.latest == next }
        try? await Task.sleep (for: .milliseconds (400))
        expect (a.manager.latest?.winner == nil && b.manager.latest?.winner == nil, "match goes on")
    }
    do { // Drops that don't come back: both devices agree who lost
        let (a, b) = await matched (Center ())
        a.manager.didEnterBackground (); a.link.cut ()
        await until ("leaving the app loses") { a.manager.latest?.winner == b.manager.mySide && b.manager.latest?.winner == b.manager.mySide }
        let (c, d) = await matched (Center ())
        c.link.isOnline = false; c.link.cut ()
        await until ("losing the network loses") { c.manager.latest?.winner == d.manager.mySide && d.manager.latest?.winner == d.manager.mySide }
    }
    do { // Idle opponent
        let (a, b) = await matched (Center (), .init (hello: 0.05, handshake: 0.3, join: 0.4, turn: 0.2, grace: 0.2, reconnect: 0.2, close: 0.05))
        let idle = a.manager.latest!.active == a.manager.mySide ? a : b, waiting = idle === a ? b : a
        var expired = false; idle.manager.onTurnExpired = { expired = true }
        await until ("own clock runs out first") { expired }
        await until ("unresponsive opponent forfeits") { waiting.manager.latest?.winner == waiting.manager.mySide && idle.manager.latest?.winner == waiting.manager.mySide }
    }
}

let started = Date ()
testRules (); print ("rules done")
testNewCards (); print ("new cards done")
testProgress (); testPlayer (); testLabours (); testLeagues (); print ("progress done")
testGuide (); print ("guide done")
testInvariants (); print ("invariants done")
testAI (); print ("ai done")
await testOnline (); print ("online done")
print ("\(checks) checks, \(failures) failures, \(Int (Date ().timeIntervalSince (started))) s")
exit (failures == 0 ? 0 : 1)
