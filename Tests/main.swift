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

/// A pretend server. Values go through JSON like the real thing, and callbacks are async.
@MainActor final class Server {
    var rooms: [String: Room] = [:], matches: [String: Data] = [:], forfeits: [String: Side] = [:]
    var clients: [Client] = []
}
@MainActor final class Client: MatchTransport {
    let s: Server; var online = true; var armed: [String: Side] = [:]
    var roomObs: [String: [@MainActor (Room?) -> Void]] = [:]
    var matchObs: [String: [@MainActor (Match) -> Void]] = [:]
    var forfeitObs: [String: [@MainActor (Side) -> Void]] = [:]
    init (_ s: Server) { self.s = s; s.clients.append (self) }
    func later (_ f: @escaping @MainActor () -> Void) { Task { @MainActor in try? await Task.sleep (for: .milliseconds (3)); if self.online { f () } } }
    func tellRoom (_ id: String) { for c in s.clients { c.roomObs [id]?.forEach { f in c.later { f (self.s.rooms [id]) } } } }
    func fetchRooms (_ done: @escaping @MainActor (Result<[Room], Error>) -> Void) { later { done (.success (Array (self.s.rooms.values))) } }
    func createRoom (_ room: Room, _ done: @escaping @MainActor (Error?) -> Void) { s.rooms [room.id] = room; later { done (nil) } }
    func claimRoom (_ id: String, guest: String, _ done: @escaping @MainActor (Bool) -> Void) {
        later { let ok = self.s.rooms [id] != nil && self.s.rooms [id]!.guest == nil
            if ok { self.s.rooms [id]!.guest = guest; self.tellRoom (id) }; done (ok) }
    }
    func observeRoom (_ id: String, _ f: @escaping @MainActor (Room?) -> Void) { roomObs [id, default: []].append (f); later { f (self.s.rooms [id]) } }
    func stopObservingRoom (_ id: String) { roomObs [id] = nil }
    func removeRoom (_ id: String) { s.rooms [id] = nil; tellRoom (id) }
    func publish (_ m: Match, room: String) {
        guard online else { return }
        s.matches [room] = try! JSONEncoder ().encode (m)
        for c in s.clients { c.matchObs [room]?.forEach { f in c.later { f (m) } } }
    }
    func observeMatch (_ id: String, _ f: @escaping @MainActor (Match) -> Void) {
        matchObs [id, default: []].append (f)
        later { if let d = self.s.matches [id] { f (try! JSONDecoder ().decode (Match.self, from: d)) } }
    }
    func observeForfeit (_ id: String, _ f: @escaping @MainActor (Side) -> Void) { forfeitObs [id, default: []].append (f); later { if let x = self.s.forfeits [id] { f (x) } } }
    func setForfeit (_ side: Side, room: String) { s.forfeits [room] = side; for c in s.clients { c.forfeitObs [room]?.forEach { f in c.later { f (side) } } } }
    func armForfeit (_ side: Side, room: String) { armed [room] = side }
    func disarmForfeit (room: String) { armed [room] = nil }
    func stopObservingMatch (_ id: String) { matchObs [id] = nil; forfeitObs [id] = nil }
    func removeMatch (_ id: String) { s.matches [id] = nil; s.forfeits [id] = nil }
    func disconnect () { online = false; for (id, side) in armed { setForfeit (side, room: id) } }
}

@MainActor func until (_ what: String, _ ok: () -> Bool) async {
    for _ in 0..<300 { if ok () { break }; try? await Task.sleep (for: .milliseconds (10)) }
    expect (ok (), what)
}

@MainActor func testOnline () async {
    let quick = MultiplayerManager.Timing (hostReply: 0.2, rescan: 0.1, turn: 30, grace: 1, cleanup: 0.05)
    func pair (_ s: Server, _ t: MultiplayerManager.Timing) -> (MultiplayerManager, Client, MultiplayerManager, Client) {
        let c = Client (s), d = Client (s)
        return (MultiplayerManager (transport: c, timing: t), c, MultiplayerManager (transport: d, timing: t), d)
    }
    do { // Both search at the same instant, then play a whole game in step
        let s = Server (); let (a, _, b, _) = pair (s, quick)
        a.findMatch (); b.findMatch ()
        await until ("simultaneous searchers meet") { a.state == .matched && b.state == .matched }
        expect (a.mySide != b.mySide && a.latest == b.latest, "same match, opposite sides")
        for _ in 0..<1500 {
            guard let m = a.latest, m.winner == nil else { break }
            let actor = a.mySide == m.active ? a : b, other = actor === a ? b : a
            var next = m; next.apply (AIPlayer.nextAction (in: m, difficulty: .mortal)); actor.send (next)
            for _ in 0..<400 where other.latest != next { try? await Task.sleep (for: .milliseconds (1)) }
            if other.latest != next { expect (false, "clients in sync"); break }
        }
        expect (a.latest?.winner != nil && a.latest == b.latest, "both see the same winner")
        a.leave (); b.leave ()
        await until ("finished game is cleaned up") { s.matches.isEmpty && s.rooms.isEmpty }
    }
    do { // Three players, one room
        let s = Server (); let (a, _, b, _) = pair (s, quick); let c = MultiplayerManager (transport: Client (s), timing: quick)
        a.findMatch (); try? await Task.sleep (for: .milliseconds (40)); b.findMatch (); c.findMatch ()
        await until ("host is matched") { a.state == .matched }
        await until ("exactly one guest gets in") { (b.state == .matched) != (c.state == .matched) }
        try? await Task.sleep (for: .milliseconds (300))
        expect ((b.state == .matched) != (c.state == .matched), "third player keeps waiting")
    }
    do { // Ghost and old-version rooms
        let s = Server (); let (a, _, b, _) = pair (s, quick)
        s.rooms ["ghost"] = Room (id: "ghost", version: 3, isPrivate: false, createdAt: 1)
        s.rooms ["old"] = Room (id: "old", version: 2, isPrivate: false, createdAt: 0)
        a.findMatch (); try? await Task.sleep (for: .milliseconds (350)); b.findMatch ()
        await until ("players get past a ghost room") { a.state == .matched && b.state == .matched }
        expect (s.rooms ["old"]?.guest == nil, "old versions are left alone")
    }
    do { // Private codes
        let s = Server (); let (a, _, b, _) = pair (s, quick); let c = MultiplayerManager (transport: Client (s), timing: quick)
        a.hostPrivate ()
        guard case .hosting (let code) = a.state else { expect (false, "has a code"); return }
        try? await Task.sleep (for: .milliseconds (30)); c.findMatch (); try? await Task.sleep (for: .milliseconds (100))
        expect (c.state == .searching, "public search skips private rooms")
        b.joinPrivate (code: " \(code.lowercased ()) ")
        await until ("friends connect by code") { a.state == .matched && b.state == .matched }
        let d = MultiplayerManager (transport: Client (s), timing: quick); d.joinPrivate (code: "ZZZZZ")
        await until ("wrong code explains itself") { if case .failed = d.state { return true }; return false }
    }
    do { // Quit, disconnect
        let s = Server (); let (a, _, b, bc) = pair (s, quick)
        a.findMatch (); b.findMatch (); await until ("matched") { a.state == .matched && b.state == .matched }
        bc.disconnect ()
        await until ("disconnect forfeits") { a.latest?.winner == a.mySide }
        let s2 = Server (); let (c, _, d, _) = pair (s2, quick)
        c.findMatch (); d.findMatch (); await until ("matched") { c.state == .matched && d.state == .matched }
        var late = c.latest!; late.apply (.endTurn)
        d.leave (); c.send (late)
        await until ("a move sent at the same time can't erase a forfeit") { c.latest?.winner == c.mySide }
    }
    do { // Idle opponent
        let s = Server (); let (a, _, b, _) = pair (s, .init (hostReply: 0.2, rescan: 0.1, turn: 0.2, grace: 0.2, cleanup: 0.05))
        a.findMatch (); b.findMatch (); await until ("matched") { a.state == .matched && b.state == .matched }
        let idle = a.latest!.active == a.mySide ? a : b, waiting = idle === a ? b : a
        var expired = false; idle.onTurnExpired = { expired = true }
        await until ("own clock runs out first") { expired }
        await until ("unresponsive opponent forfeits") { waiting.latest?.winner == waiting.mySide }
    }
}

let started = Date ()
testRules (); print ("rules done")
testInvariants (); print ("invariants done")
testAI (); print ("ai done")
await testOnline (); print ("online done")
print ("\(checks) checks, \(failures) failures, \(Int (Date ().timeIntervalSince (started))) s")
exit (failures == 0 ? 0 : 1)
