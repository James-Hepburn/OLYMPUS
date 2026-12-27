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
        expect (m.cast ("Prometheus's Fire", at: .creature (id)) && m.one.attack (at: 0) == 5, "fire +2")
        expect (m.cast ("Shield of Sparta", at: .creature (id)) && m.one.board [0].currentHealth == 5, "sparta +3")
        var n = m; n.apply (.endTurn)
        expect (n.one.attack (at: 0) == 3 && n.one.board [0].currentHealth == 5, "fire expires, sparta stays")
        expect (m.strike ("Cyclops", "Medusa"), "attack medusa")
        expect (m.one.board.isEmpty && m.two.board.isEmpty, "medusa kills attacker, 5 damage kills medusa")
        let dead = m.one.discard.first { $0.name == "Cyclops" }!
        expect (dead == dead.fresh () && dead.currentHealth == 2, "discarded card is reset")
    }
    do { // Ares aura follows Ares
        var m = setup (mine: ["Cyclops"], theirs: ["Medusa"], hand: ["Ares"])
        expect (m.cast ("Ares") && m.one.attack (at: 0) == 4 && m.one.attack (at: 1) == 6, "ares buffs others only")
        m.one.board [1].canAttack = true
        expect (m.strike ("Ares", "Medusa") && m.one.attack (at: 0) == 3, "aura ends when ares dies")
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

/// Random play: nothing may crash, duplicate, vanish, or offer an illegal move.
func testInvariants () {
    for _ in 0..<400 {
        var m = Match (first: Bool.random () ? .one : .two)
        for _ in 0..<600 where m.winner == nil {
            let action = m.legalActions ().randomElement ()!
            expect (m.apply (action), "legal action applies: \(action)")
            for s in [Side.one, .two] {
                let p = m [s], all = p.hand + p.board + p.deck + p.discard
                let real = all.filter { !$0.isToken }
                expect (real.count == 28 && Set (real.map (\.name)).count == 28, "each player always owns the same 28 cards")
                expect (!(p.hand + p.deck + p.discard).contains (where: \.isToken), "tokens only on the board")
                expect (p.mana >= 0 && p.board.count <= 7 && p.hand.count <= 10 && p.board.allSatisfy { $0.currentHealth > 0 }, "limits hold")
            }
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
    let godRate = series (.god, .hero, games: 100)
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
        expect (MultiplayerManager.group (for: "ABCDE") == 403688312, "groups are the same on every device")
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
testGuide (); print ("guide done")
testInvariants (); print ("invariants done")
testAI (); print ("ai done")
await testOnline (); print ("online done")
print ("\(checks) checks, \(failures) failures, \(Int (Date ().timeIntervalSince (started))) s")
exit (failures == 0 ? 0 : 1)
